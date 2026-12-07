-- Isolated work-hour reporting integration. All fixtures are rolled back.
DO $test$
DECLARE a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); peer uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); ss uuid:=gen_random_uuid(); sh uuid; b timestamptz:='2026-12-01 06:00+00'; e timestamptz:=b+interval '336 hours'; r jsonb; m jsonb; n integer:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic report integration',true),(a2,'Synthetic report external',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[o,s,peer]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(os,o),(ss,s);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(o,'Fictional officer','Patrol','Officer',true),(s,'Fictional sergeant','Patrol','Sergeant',true),(peer,'Fictional peer','Patrol','Officer',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,s,'Sergeant','Patrol','Alpha',true),(a,peer,'Officer','Patrol','Bravo',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled,supervisor_id) VALUES(a,o,'Officer','Patrol','Alpha',true,s);
 INSERT INTO public.wf_shifts(agency_id,shift_name,begins_at,ends_at) VALUES(a,'Alpha',b+interval '12 hours',b+interval '24 hours') RETURNING id INTO sh;
 INSERT INTO public.wf_shift_assignments(agency_id,shift_id,user_id) VALUES(a,sh,o);
 INSERT INTO public.wf_absences(agency_id,user_id,kind,begins_at,ends_at,approved) VALUES(a,o,'vacation',b+interval '20 hours',b+interval '24 hours',true);
 INSERT INTO public.wf_details(agency_id,safe_description,begins_at,ends_at,assigned_user) VALUES(a,'Fictional detail',b+interval '1 day 12 hours',b+interval '1 day 16 hours',o);
 INSERT INTO wf_secure.work_hour_entries(agency_id,employee_id,category,begins_at,ends_at,state,entered_by) VALUES
 (a,o,'patrol',b+interval '12 hours',b+interval '20 hours','worked',s),
 (a,o,'overtime',b+interval '2 days 12 hours',b+interval '2 days 14 hours','worked',s),
 (a,o,'activated_on_call',b+interval '3 days 12 hours',b+interval '3 days 13 hours','worked',s),
 (a,o,'training',b+interval '4 days 12 hours',b+interval '4 days 15 hours','worked',s),
 (a,o,'division_assignment',b+interval '5 days 12 hours',b+interval '5 days 17 hours','worked',s),
 (a,peer,'training',b+interval '4 days',b+interval '4 days 2 hours','worked',s);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 r:=public.wf_work_hours_report(a,b,e);
 IF jsonb_array_length(r->'employees')<>1 OR r->'employees'->0->>'employee_id' IS DISTINCT FROM o::text THEN RAISE EXCEPTION 'FAIL personal scope';END IF;n:=n+1;
 m:=r->'employees'->0->'metrics';
 IF (m->'categories'->>'patrol')::numeric IS DISTINCT FROM 8 THEN RAISE EXCEPTION 'FAIL patrol and leave reconciliation';END IF;n:=n+1;
 IF (m->'categories'->>'security_detail')::numeric IS DISTINCT FROM 4 OR (m->'categories'->>'overtime')::numeric IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'FAIL detail and overtime';END IF;n:=n+1;
 IF (m->'categories'->>'activated_on_call')::numeric IS DISTINCT FROM 1 OR (m->'categories'->>'training')::numeric IS DISTINCT FROM 3 OR (m->'categories'->>'division_assignment')::numeric IS DISTINCT FROM 5 THEN RAISE EXCEPTION 'FAIL remaining categories';END IF;n:=n+1;
 IF (m->>'projected_hours')::numeric IS DISTINCT FROM 23 OR (m->>'worked_hours')::numeric IS DISTINCT FROM 19 THEN RAISE EXCEPTION 'FAIL union/actual distinction';END IF;n:=n+1;
 IF r->>'authoritative' IS DISTINCT FROM 'false' OR r->>'activation_locked' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'FAIL report lock';END IF;n:=n+1;
 BEGIN PERFORM public.wf_work_hours_report(a,b+interval '1 hour',e+interval '1 hour');RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL nonmidnight';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 PERFORM public.wf_work_hours_report(a,'2026-03-01 06:00+00','2026-03-15 05:00+00');n:=n+1;
 PERFORM public.wf_work_hours_report(a,'2026-10-25 05:00+00','2026-11-08 06:00+00');n:=n+1;
 BEGIN PERFORM public.wf_work_hours_report(a2,b,e);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL external agency';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',s,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 r:=public.wf_work_hours_report(a,b,e);
 IF jsonb_array_length(r->'employees')<>2 OR EXISTS(SELECT 1 FROM jsonb_array_elements(r->'employees') j WHERE j->>'employee_id'=peer::text) THEN RAISE EXCEPTION 'FAIL supervisor scope';END IF;n:=n+1;
 BEGIN PERFORM public.wf_work_hours_acknowledge(a,o,b+interval '1 hour',e+interval '1 hour','Fictional reason');RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL acknowledgment period';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 IF n<>12 THEN RAISE EXCEPTION 'FAIL count %',n;END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional work-hour records';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;