DO $test$
DECLARE a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); l uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); ss uuid:=gen_random_uuid(); sh uuid; op uuid; vol uuid; t uuid; other_t uuid; b timestamptz:=now()+interval '5 days'; r jsonb; passed integer:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic request tracking',true),(a2,'Synthetic request tracking external',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[o,s,l]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(os,o),(ss,s);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(o,'Fictional employee','Patrol','Officer',true),(s,'Fictional reviewer','Patrol','Sergeant',true),(l,'Fictional lieutenant','Patrol','Lieutenant',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,o,'Officer','Patrol','Alpha',true),(a,s,'Sergeant','Patrol','Alpha',true),(a,l,'Lieutenant','Patrol','Bravo',true),(a2,s,'Sergeant','Patrol','Alpha',true);
 INSERT INTO public.wf_shifts(agency_id,shift_name,begins_at,ends_at) VALUES(a,'Bravo',b,b+interval '12 hours') RETURNING id INTO sh;
 INSERT INTO wf_secure.coverage_opportunities(agency_id,shift_id,begins_at,ends_at,required_role,positions,created_by) VALUES(a,sh,b,b+interval '12 hours','patrol',1,l) RETURNING id INTO op;
 INSERT INTO wf_secure.coverage_volunteers(opportunity_id,employee_id,releasing_supervisor,receiving_supervisor) VALUES(op,o,s,l) RETURNING id INTO vol;
 INSERT INTO wf_secure.time_entry_requests(agency_id,employee_id,submitted_by,category,begins_at,ends_at,reason) VALUES(a,o,o,'training',now()-interval '2 days',now()-interval '2 days'+interval '1 hour','Fictional time') RETURNING id INTO t;
 INSERT INTO wf_secure.time_entry_requests(agency_id,employee_id,submitted_by,category,begins_at,ends_at,reason) VALUES(a,s,s,'training',now()-interval '2 days',now()-interval '2 days'+interval '1 hour','Fictional other time') RETURNING id INTO other_t;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 r:=public.wf_my_requests_summary(a);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r) j WHERE j->>'id'=vol::text AND j->>'kind'='Coverage Volunteer (v2)' AND j->>'status'='releasing') THEN RAISE EXCEPTION 'FAIL coverage status';END IF;passed:=passed+1;
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r) j WHERE j->>'id'=t::text AND j->>'status'='pending') THEN RAISE EXCEPTION 'FAIL time status';END IF;passed:=passed+1;
 IF jsonb_array_length(r)<>2 THEN RAISE EXCEPTION 'FAIL peer isolation';END IF;passed:=passed+1;
 BEGIN PERFORM public.wf_my_requests_summary(a2);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL external agency';EXCEPTION WHEN insufficient_privilege THEN passed:=passed+1;END;
 UPDATE wf_secure.time_entry_requests SET status='denied',reviewed_at=now(),reviewed_by=s,review_reason='Fictional denial' WHERE id=t;
 r:=public.wf_my_requests_summary(a);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r) j WHERE j->>'id'=t::text AND j->>'status'='denied' AND (j->>'updated_at')::timestamptz>=(j->>'created_at')::timestamptz) THEN RAISE EXCEPTION 'FAIL updated time status';END IF;passed:=passed+1;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',s,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 r:=public.wf_my_requests_summary(a);
 IF jsonb_array_length(r)<>1 OR r->0->>'id' IS DISTINCT FROM other_t::text THEN RAISE EXCEPTION 'FAIL supervisor personal tracker scope';END IF;passed:=passed+1;
 IF passed<>6 THEN RAISE EXCEPTION 'FAIL count';END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional tracking fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;