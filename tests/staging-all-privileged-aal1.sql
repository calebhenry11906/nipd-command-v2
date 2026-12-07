-- Test every currently callable public privileged endpoint against simulated AAL1.
-- Owner-executed harness with fictional JWT claims, not real signed tokens or HTTP calls.
DO $test$
DECLARE f record; call_sql text; args text; passed int:=0; rejected boolean; err text;
BEGIN
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',gen_random_uuid(),'aal','aal1','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',gen_random_uuid(),'role','authenticated')::text,true);
 FOR f IN SELECT p.oid,p.proname,p.proargtypes FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.prosecdef AND has_function_privilege('authenticated',p.oid,'execute') ORDER BY p.proname LOOP
 SELECT string_agg('NULL::'||format_type(t,null),',' ORDER BY ord) INTO args FROM unnest(f.proargtypes::oid[]) WITH ORDINALITY a(t,ord);
 call_sql:=format('SELECT public.%I(%s)',f.proname,coalesce(args,''));
 rejected:=false;
 BEGIN EXECUTE call_sql;
 EXCEPTION WHEN SQLSTATE '42501' THEN GET STACKED DIAGNOSTICS err=MESSAGE_TEXT; IF err='Authenticator verification required' THEN rejected:=true; ELSE RAISE EXCEPTION 'Unexpected authorization path for %: %',f.proname,err; END IF;
 END;
 IF NOT rejected THEN RAISE EXCEPTION 'AAL1 guard missing: %',f.proname; END IF;
 passed:=passed+1;
 END LOOP;
 IF passed<>44 THEN RAISE EXCEPTION 'Endpoint inventory changed: %',passed;END IF;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;