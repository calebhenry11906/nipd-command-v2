-- Tests only explicitly fictional notification IDs; never calls the claim worker.
DO $test$
DECLARE a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); j uuid; other uuid; n int:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic terminal notification lease',true);
 INSERT INTO auth.users(id,email) VALUES(u,u::text||'@example.invalid');
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(u,'Fictional recipient','Patrol','Officer',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,u,'Officer','Patrol','Alpha',true);
 INSERT INTO public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body,state,attempts,leased_at) VALUES(a,'fictional-terminal',u,'coverage_decision','Fictional','Fictional','retrying',5,now()) RETURNING id INTO j;
 INSERT INTO public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body,state,attempts,leased_at) VALUES(a,'fictional-retry',u,'coverage_decision','Fictional','Fictional','retrying',4,now()-interval '11 minutes') RETURNING id INTO other;
 IF wf_secure.notification_expire_final_lease(j) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL current final lease';END IF;n:=n+1;
 IF wf_secure.notification_expire_final_lease(other) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL nonterminal retry';END IF;n:=n+1;
 UPDATE public.wf_notification_outbox SET leased_at=now()-interval '11 minutes' WHERE id=j;
 IF wf_secure.notification_expire_final_lease(j) IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL expired final lease';END IF;n:=n+1;
 IF NOT EXISTS(SELECT 1 FROM public.wf_notification_outbox WHERE id=j AND state='failed' AND attempts=5 AND leased_at IS NULL AND sent_at IS NULL) THEN RAISE EXCEPTION 'FAIL terminal state';END IF;n:=n+1;
 IF NOT EXISTS(SELECT 1 FROM public.wf_delivery_attempts WHERE notification_id=j AND attempt_number=5 AND outcome='failed' AND safe_error='Final delivery lease expired; provider outcome unknown') THEN RAISE EXCEPTION 'FAIL uncertain audit';END IF;n:=n+1;
 IF wf_secure.notification_expire_final_lease(j) IS DISTINCT FROM false OR (SELECT count(*) FROM public.wf_delivery_attempts WHERE notification_id=j)<>1 THEN RAISE EXCEPTION 'FAIL duplicate expiry';END IF;n:=n+1;
 BEGIN PERFORM public.wf_record_notification_delivery(j,5,true,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL stale completion';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 IF NOT EXISTS(SELECT 1 FROM public.wf_notification_outbox WHERE id=other AND state='retrying' AND attempts=4) THEN RAISE EXCEPTION 'FAIL unrelated mutation';END IF;n:=n+1;
 IF n<>8 THEN RAISE EXCEPTION 'FAIL count';END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional notification fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
END $test$;