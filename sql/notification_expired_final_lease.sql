-- Staging worker repair: terminal expired leases are failed with delivery outcome explicitly unknown.
-- No worker invocation or delivery. Private helper is not callable by application roles.
CREATE FUNCTION wf_secure.notification_expire_final_lease(p_notification uuid) RETURNS boolean
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE job public.wf_notification_outbox%ROWTYPE;
BEGIN
 SELECT * INTO job FROM public.wf_notification_outbox WHERE id=p_notification FOR UPDATE;
 IF NOT FOUND OR job.state<>'retrying' OR job.attempts<5 OR job.leased_at IS NULL OR job.leased_at>=now()-interval '10 minutes' THEN RETURN false;END IF;
 UPDATE public.wf_notification_outbox SET state='failed',leased_at=null WHERE id=job.id;
 INSERT INTO public.wf_delivery_attempts(agency_id,notification_id,attempt_number,outcome,safe_error)
 VALUES(job.agency_id,job.id,job.attempts,'failed','Final delivery lease expired; provider outcome unknown')
 ON CONFLICT(notification_id,attempt_number,outcome) DO NOTHING;
 RETURN true;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.notification_expire_final_lease(uuid) FROM PUBLIC,anon,authenticated,service_role;
CREATE OR REPLACE FUNCTION public.wf_claim_notifications(p_limit integer DEFAULT 20)
 RETURNS TABLE(notification_id uuid, agency_id uuid, recipient_id uuid, event_key text, subject text, safe_body text, attempt_number integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if current_user<>'postgres' and session_user<>'postgres'
 and current_setting('role',true)<>'service_role'
 then raise exception 'Trusted notification worker only';end if;
 if p_limit is null or p_limit<1 or p_limit>100 then raise exception 'Invalid notification batch size';end if;
 -- Resolve abandoned final attempts in bounded batches; never resend an exhausted job.
 PERFORM wf_secure.notification_expire_final_lease(x.id)
 FROM (SELECT o.id FROM public.wf_notification_outbox o WHERE o.state='retrying' AND o.attempts>=5 AND o.leased_at<now()-interval '10 minutes' ORDER BY o.leased_at FOR UPDATE SKIP LOCKED LIMIT p_limit) x;
 return query
 with candidates as (
  select o.id from public.wf_notification_outbox o
  where ((o.state='queued' and o.available_at<=now())
   or (o.state='retrying' and o.leased_at<now()-interval '10 minutes'))
   and o.attempts<5
  order by o.available_at,o.created_at for update skip locked limit p_limit
 ), claimed as (
  update public.wf_notification_outbox o
  set state='retrying',leased_at=now(),attempts=o.attempts+1
  from candidates c where o.id=c.id
  returning o.id,o.agency_id,o.recipient_id,o.event_key,o.subject,o.safe_body,o.attempts
 ), logged as (
  insert into public.wf_delivery_attempts(agency_id,notification_id,attempt_number,outcome)
  select c.agency_id,c.id,c.attempts,'claimed' from claimed c
  returning public.wf_delivery_attempts.notification_id as logged_id
 )
 select c.id,c.agency_id,c.recipient_id,c.event_key,c.subject,c.safe_body,c.attempts
 from claimed c join logged l on l.logged_id=c.id;
end $function$;
REVOKE ALL ON FUNCTION public.wf_claim_notifications(integer) FROM PUBLIC,anon,authenticated;
