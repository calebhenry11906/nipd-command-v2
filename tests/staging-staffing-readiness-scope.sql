-- Rollback synthetic staffing scope checks.
DO $test$
DECLARE a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); ss uuid:=gen_random_uuid(); cs uuid:=gen_random_uuid(); b timestamptz:=now()+interval '1 day'; r jsonb; n integer:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic staffing scope',true),(a2,'Synthetic other staffing scope',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[o,s,c]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(os,o),(ss,s),(cs,c);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(o,'Fictional officer','Patrol','Officer',true),(s,'Fictional sergeant','Patrol','Sergeant',true),(c,'Fictional captain','Patrol','Captain',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,o,'Officer','Patrol','Alpha',true),(a,s,'Sergeant','Patrol','Alpha',true),(a,c,'Captain','Patrol',null,true);
 INSERT INTO public.wf_shifts(agency_id,shift_name,begins_at,ends_at) VALUES(a,'Alpha',b,b+interval '12 hours'),(a,'Bravo',b,b+interval '12 hours'),(a2,'Alpha',b,b+interval '12 hours');
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 r:=public.wf_staffing_readiness(a);
 IF jsonb_array_length(r->'shifts')<>0 THEN RAISE EXCEPTION 'FAIL officer scope';END IF;n:=n+1;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',s,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 r:=public.wf_staffing_readiness(a);
 IF jsonb_array_length(r->'shifts')<>1 OR r->'shifts'->0->>'shift_name' IS DISTINCT FROM 'Alpha' THEN RAISE EXCEPTION 'FAIL sergeant shift scope';END IF;n:=n+1;
 UPDATE public.wf_members SET division='Communications' WHERE agency_id=a AND user_id=s;
 IF jsonb_array_length(public.wf_staffing_readiness(a)->'shifts')<>0 THEN RAISE EXCEPTION 'FAIL nonpatrol assigned scope';END IF;n:=n+1;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',c,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',cs,'role','authenticated')::text,true);
 r:=public.wf_staffing_readiness(a);
 IF jsonb_array_length(r->'shifts')<>2 THEN RAISE EXCEPTION 'FAIL department scope';END IF;n:=n+1;
 IF r->>'authoritative' IS DISTINCT FROM 'false' OR r->>'alerts_enabled' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'FAIL lock';END IF;n:=n+1;
 BEGIN PERFORM public.wf_staffing_readiness(a2);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL external agency';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 IF n<>6 THEN RAISE EXCEPTION 'FAIL count';END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback scope fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;