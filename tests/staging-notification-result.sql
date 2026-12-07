-- No worker claim or external send. Exercise only fictional notification IDs in rollback scope.
DO $test$
DECLARE a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); j uuid; n int:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic notification result',true);
 INSERT INTO auth.users(id,email) VALUES(u,u::text||'@example.invalid');
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(u,'Fictional recipient','Patrol','Officer',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,u,'Officer','Patrol','Alpha',true);
 INSERT INTO public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body,state,attempts,leased_at) VALUES(a,'fictional-event',u,'coverage_decision','Fictional subject','Fictional content','retrying',1,now()) RETURNING id INTO j;
 INSERT INTO public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body) VALUES(a,'fictional-event',u,'coverage_decision','Duplicate','Fictional content') ON CONFLICT DO NOTHING;
 IF (select count(*) from public.wf_notification_outbox where agency_id=a)<>1 THEN RAISE EXCEPTION 'FAIL duplicate enqueue';END IF;n:=n+1;
 BEGIN PERFORM public.wf_record_notification_delivery(j,null,true,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL null attempt';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 BEGIN PERFORM public.wf_record_notification_delivery(j,1,null,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL null result';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 BEGIN PERFORM public.wf_record_notification_delivery(j,2,true,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL stale attempt';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 IF public.wf_record_notification_delivery(j,1,false,'Fictional failure') IS DISTINCT FROM 'retry_queued' THEN RAISE EXCEPTION 'FAIL retry';END IF;n:=n+1;
 IF NOT EXISTS(select 1 from public.wf_notification_outbox where id=j and state='queued' and available_at>now() and leased_at is null) THEN RAISE EXCEPTION 'FAIL retry state';END IF;n:=n+1;
 BEGIN PERFORM public.wf_record_notification_delivery(j,1,true,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL replay';EXCEPTION WHEN SQLSTATE 'P0001' THEN n:=n+1;END;
 UPDATE public.wf_notification_outbox SET state='retrying',attempts=2,leased_at=now() WHERE id=j;
 IF public.wf_record_notification_delivery(j,2,true,null) IS DISTINCT FROM 'sent' THEN RAISE EXCEPTION 'FAIL recorded success';END IF;n:=n+1;
 IF NOT EXISTS(select 1 from public.wf_notification_outbox where id=j and state='sent' and sent_at is not null and leased_at is null) THEN RAISE EXCEPTION 'FAIL sent state';END IF;n:=n+1;
 IF (select count(*) from public.wf_delivery_attempts where notification_id=j and outcome in ('sent','retry_queued'))<>2 THEN RAISE EXCEPTION 'FAIL attempt audit';END IF;n:=n+1;
 IF n<>10 THEN RAISE EXCEPTION 'FAIL count';END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fictional outbox only';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;END;
END $test$;