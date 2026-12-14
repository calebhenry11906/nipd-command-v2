-- Gate remains closed. Creating a fictional shift can enqueue an unrelated staffing notice.
DO $test$
DECLARE a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); sg uuid:=gen_random_uuid(); lt uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid(); sh uuid; opp uuid; vol uuid; b timestamptz:=now()+interval '30 days'; e timestamptz:=b+interval '12 hours'; n int:=0; initial_outbox bigint;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic releasing authority',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[u,sg,lt]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(sid,lt);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(u,'Fictional officer','Patrol','Officer',true),(sg,'Fictional sergeant','Patrol','Sergeant',true),(lt,'Fictional lieutenant','Patrol','Lieutenant',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,lt,'Lieutenant','Patrol','Bravo',true),(a,sg,'Sergeant','Patrol','Alpha',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled,supervisor_id) VALUES(a,u,'Officer','Patrol','Alpha',true,sg);
 INSERT INTO public.wf_shifts(agency_id,shift_name,begins_at,ends_at) VALUES(a,'Bravo',b,e) RETURNING id INTO sh;
 INSERT INTO public.wf_shift_supervisors(agency_id,shift_id,supervisor_id,enabled) VALUES(a,sh,lt,true);
 INSERT INTO wf_secure.coverage_opportunities(agency_id,shift_id,begins_at,ends_at,required_role,positions,created_by) VALUES(a,sh,b,e,'patrol',1,lt) RETURNING id INTO opp;
 INSERT INTO wf_secure.coverage_volunteers(opportunity_id,employee_id,releasing_supervisor,receiving_supervisor,status,releasing_approved_by) VALUES(opp,u,sg,lt,'receiving',sg) RETURNING id INTO vol;
 SELECT count(*) INTO initial_outbox FROM public.wf_notification_outbox WHERE agency_id=a;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',lt,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',sid,'role','authenticated')::text,true);
 BEGIN PERFORM wf_secure.coverage_finalize_assignment(vol,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL gate bypass';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM NOT LIKE 'Coverage locked%' THEN RAISE;END IF;n:=n+1;END;
 UPDATE public.staff_access SET enabled=false WHERE user_id=sg;
 BEGIN PERFORM wf_secure.coverage_finalize_assignment(vol,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL revoked releasing supervisor';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Current releasing supervisor authority required' THEN RAISE;END IF;n:=n+1;END;
 UPDATE public.staff_access SET enabled=true WHERE user_id=sg;
 UPDATE public.wf_members SET supervisor_id=lt WHERE agency_id=a AND user_id=u;
 BEGIN PERFORM wf_secure.coverage_finalize_assignment(vol,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL changed supervisor';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Current releasing supervisor authority required' THEN RAISE;END IF;n:=n+1;END;
 UPDATE public.wf_members SET supervisor_id=sg WHERE agency_id=a AND user_id=u;
 UPDATE public.wf_members SET rank='Officer' WHERE agency_id=a AND user_id=sg;
 BEGIN PERFORM wf_secure.coverage_finalize_assignment(vol,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL lost permission';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Current releasing supervisor authority required' THEN RAISE;END IF;n:=n+1;END;
 IF EXISTS(SELECT 1 FROM wf_secure.coverage_confirmed_assignments WHERE agency_id=a) OR (SELECT count(*) FROM public.wf_notification_outbox WHERE agency_id=a)<>initial_outbox OR EXISTS(SELECT 1 FROM public.wf_notification_outbox WHERE agency_id=a AND event_key='coverage-v2-confirmed:'||vol::text) THEN RAISE EXCEPTION 'FAIL assignment or outbox side effects';END IF;n:=n+1;
 IF n<>5 THEN RAISE EXCEPTION 'FAIL count %',n;END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional supervisor fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;