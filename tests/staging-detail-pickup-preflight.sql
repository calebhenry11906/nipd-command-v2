-- Fictional detail pickup checks; no reassignment or notification is performed.
DO $test$
DECLARE a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); r uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid(); did uuid; tid uuid; start_at timestamptz:=now()+interval '5 days'; finish_at timestamptz:=start_at+interval '4 hours'; j jsonb; n int:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic detail preflight',true),(b,'Synthetic detail external',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[o,r]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(sid,r);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(o,'Fictional releasing officer','Patrol','Officer',true),(r,'Fictional receiving officer','Patrol','Officer',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,o,'Officer','Patrol','Alpha',true),(a,r,'Officer','Patrol','Bravo',true),(b,r,'Officer','Patrol','Alpha',true);
 INSERT INTO public.wf_details(agency_id,safe_description,begins_at,ends_at,assigned_user) VALUES(a,'Fictional detail',start_at,finish_at,o) RETURNING id INTO did;
 INSERT INTO public.wf_detail_transfers(agency_id,detail_id,releasing_user,status) VALUES(a,did,o,'available') RETURNING id INTO tid;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',r,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',sid,'role','authenticated')::text,true);
 j:=wf_secure.detail_pickup_preflight_candidate(a,tid);
 IF j->>'activation_locked' IS DISTINCT FROM 'true' OR j->>'approval_required' IS DISTINCT FROM 'true' OR (j->>'continuous_hours')::numeric<>4 THEN RAISE EXCEPTION 'FAIL valid preflight';END IF;n:=n+1;
 IF NOT EXISTS(SELECT 1 FROM public.wf_details WHERE id=did AND assigned_user=o) OR NOT EXISTS(SELECT 1 FROM public.wf_detail_transfers WHERE id=tid AND status='available' AND receiving_user IS NULL) THEN RAISE EXCEPTION 'FAIL preflight mutated assignment';END IF;n:=n+1;
 BEGIN PERFORM wf_secure.detail_pickup_preflight_candidate(b,tid);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL cross agency';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 INSERT INTO public.wf_absences(agency_id,user_id,kind,begins_at,ends_at,approved) VALUES(a,r,'training',start_at,finish_at,true);
 BEGIN PERFORM wf_secure.detail_pickup_preflight_candidate(a,tid);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL training conflict';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 DELETE FROM public.wf_absences WHERE agency_id=a AND user_id=r;
 INSERT INTO wf_secure.work_hour_entries(agency_id,employee_id,category,begins_at,ends_at,state,entered_by) VALUES(b,r,'division_assignment',start_at,finish_at,'planned',r);
 BEGIN PERFORM wf_secure.detail_pickup_preflight_candidate(a,tid);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL cross agency overlap';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 DELETE FROM wf_secure.work_hour_entries WHERE agency_id=b AND employee_id=r;
 INSERT INTO wf_secure.work_hour_entries(agency_id,employee_id,category,begins_at,ends_at,state,entered_by) VALUES(b,r,'division_assignment',start_at-interval '14 hours',start_at,'planned',r);
 j:=wf_secure.detail_pickup_preflight_candidate(a,tid);
 IF (j->>'continuous_hours')::numeric<>18 THEN RAISE EXCEPTION 'FAIL exactly 18';END IF;n:=n+1;
 UPDATE wf_secure.work_hour_entries SET begins_at=start_at-interval '14 hours 1 minute' WHERE agency_id=b AND employee_id=r;
 BEGIN PERFORM wf_secure.detail_pickup_preflight_candidate(a,tid);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL >18 hours';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 DELETE FROM wf_secure.work_hour_entries WHERE agency_id=b AND employee_id=r;
 UPDATE public.wf_details SET assigned_user=NULL WHERE id=did;
 BEGIN PERFORM wf_secure.detail_pickup_preflight_candidate(a,tid);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL changed assignment';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 IF n<>8 THEN RAISE EXCEPTION 'FAIL count %',n;END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback detail fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;