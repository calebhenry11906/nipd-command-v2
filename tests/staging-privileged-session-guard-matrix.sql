-- Owner-only synthetic JWT checks. Never calls real Auth or a notification worker.
-- Public and private authenticated SECURITY DEFINER functions, including wrapper dependencies.
DO $test$
DECLARE f record; call_sql text; args text; scenario int; rejected boolean; err text; expected text; n int:=0; pub int:=0; priv int:=0; actor uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid();
BEGIN
 FOR f IN SELECT s.nspname,p.oid,p.proname,p.proargtypes FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace WHERE s.nspname IN ('public','wf_secure') AND p.prosecdef AND has_function_privilege('authenticated',p.oid,'execute') ORDER BY s.nspname,p.proname LOOP
  IF f.nspname='public' THEN pub:=pub+1;ELSE priv:=priv+1;END IF;
  SELECT string_agg('NULL::'||format_type(t,null),',' ORDER BY ord) INTO args FROM unnest(f.proargtypes::oid[]) WITH ORDINALITY a(t,ord);
  call_sql:=format('SELECT %I.%I(%s)',f.nspname,f.proname,coalesce(args,''));
  FOR scenario IN 1..3 LOOP
   expected:=CASE scenario WHEN 1 THEN 'Authenticator verification required' WHEN 2 THEN 'Authentication token expired or invalid' ELSE 'Authentication session revoked or expired' END;
   PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'aal',CASE WHEN scenario=1 THEN 'aal1' ELSE 'aal2' END,'exp',extract(epoch FROM now()+CASE WHEN scenario=2 THEN interval '-1 hour' ELSE interval '1 hour' END)::bigint,'session_id',sid,'role','authenticated')::text,true);
   rejected:=false;
   BEGIN EXECUTE call_sql;
   EXCEPTION WHEN insufficient_privilege THEN GET STACKED DIAGNOSTICS err=MESSAGE_TEXT;IF err=expected THEN rejected:=true;ELSE RAISE EXCEPTION 'Unexpected guard path %.%: %',f.nspname,f.proname,err;END IF;
   END;
   IF NOT rejected THEN RAISE EXCEPTION 'Guard missing %.% scenario %',f.nspname,f.proname,scenario;END IF;
   n:=n+1;
  END LOOP;
 END LOOP;
 IF pub<>44 OR priv<>11 OR n<>165 THEN RAISE EXCEPTION 'Endpoint inventory changed: public %, private %, checks %',pub,priv,n;END IF;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;