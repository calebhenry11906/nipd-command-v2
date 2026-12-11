-- Owner-only rollback harness: fictional data and simulated claims, no external sends.
DO $test$
DECLARE a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); peer uuid:=gen_random_uuid(); other uuid:=gen_random_uuid(); cs uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); ps uuid:=gen_random_uuid(); r uuid; r2 uuid; h timestamptz:=now()+interval '10 days'; t timestamptz; j jsonb; n int:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic court fixture',true),(b,'Synthetic court other agency',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[c,o,peer,other]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(cs,c),(os,o),(ps,peer);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(c,'Fictional clerk','Records','Officer',true),(o,'Fictional officer','Patrol','Officer',true),(peer,'Fictional peer','Patrol','Officer',true),(other,'Fictional outside officer','Patrol','Officer',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,c,'Officer','Records',null,true),(a,o,'Officer','Patrol','Alpha',true),(a,peer,'Officer','Patrol','Bravo',true),(b,other,'Officer','Patrol','Alpha',true);
 INSERT INTO wf_secure.court_subpoena_access(agency_id,user_id,can_enter,can_view_all) VALUES(a,c,true,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',c,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',cs,'role','authenticated')::text,true);
 r:=wf_secure.court_enter_candidate(a,o,'FICTIONAL-01','district',h);
 r2:=wf_secure.court_enter_candidate(a,peer,'FICTIONAL-02','city',h+interval '1 day');
 IF r IS NULL OR r2 IS NULL THEN RAISE EXCEPTION 'FAIL entry';END IF;n:=n+1;
 BEGIN PERFORM wf_secure.court_enter_candidate(a,o,'FICTIONAL-01','district',h);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL duplicate';EXCEPTION WHEN unique_violation THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.court_enter_candidate(a,other,'FICTIONAL-X','city',h);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL cross agency';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.court_enter_candidate(a,o,'FICTIONAL-X','other',h);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL court type';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 j:=wf_secure.court_calendar_candidate(a,true,now(),h+interval '2 days');
 IF jsonb_array_length(j)<>2 OR j->0->>'court_type' IS DISTINCT FROM 'district' OR j->1->>'court_type' IS DISTINCT FROM 'city' THEN RAISE EXCEPTION 'FAIL calendar';END IF;n:=n+1;
 BEGIN PERFORM wf_secure.court_acknowledge_candidate(a,r,'Fictional clerk',true);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL clerk signs for officer';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 BEGIN PERFORM wf_secure.court_enter_candidate(a,o,'FICTIONAL-X','city',h);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL officer enters';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.court_calendar_candidate(a,true,now(),h+interval '2 days');RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL officer all calendar';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 j:=wf_secure.court_calendar_candidate(a,false,now(),h+interval '2 days');
 IF jsonb_array_length(j)<>1 OR j->0->>'id' IS DISTINCT FROM r::text OR j->0->>'signed_at' IS NOT NULL THEN RAISE EXCEPTION 'FAIL own unsigned calendar';END IF;n:=n+1;
 BEGIN PERFORM wf_secure.court_acknowledge_candidate(a,r2,'Fictional officer',true);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL peer receipt';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.court_acknowledge_candidate(a,r,'Fictional officer',false);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL missing consent';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 t:=wf_secure.court_acknowledge_candidate(a,r,'Fictional officer',true);
 IF NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_receipts x JOIN wf_secure.court_subpoenas s ON s.id=x.subpoena_id WHERE x.subpoena_id=r AND x.officer_id=o AND x.signed_at=t AND t>=s.entered_at AND x.acknowledged_snapshot->>'case_number'='FICTIONAL-01') THEN RAISE EXCEPTION 'FAIL receipt snapshot';END IF;n:=n+1;
 BEGIN PERFORM wf_secure.court_acknowledge_candidate(a,r,'Fictional officer',true);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL duplicate receipt';EXCEPTION WHEN unique_violation THEN n:=n+1;END;
 IF NOT EXISTS(SELECT 1 FROM public.wf_audit WHERE agency_id=a AND actor_id=o AND target_id=r AND action='court_receipt_candidate') THEN RAISE EXCEPTION 'FAIL audit';END IF;n:=n+1;
 IF (SELECT count(*) FROM wf_secure.court_reminder_preview(h,now()))<>4 OR (SELECT count(*) FROM wf_secure.court_reminder_preview(h,h-interval '1 hour'))<>0 THEN RAISE EXCEPTION 'FAIL reminder preview';END IF;n:=n+1;
 UPDATE public.staff_access SET enabled=false WHERE user_id=o;
 BEGIN PERFORM wf_secure.court_calendar_candidate(a,false,now(),h+interval '2 days');RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL disabled employee';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 IF n<>16 THEN RAISE EXCEPTION 'FAIL assertion count %',n;END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional court fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;