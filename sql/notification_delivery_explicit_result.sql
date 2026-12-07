-- Fail closed on ambiguous notification attempt results; no worker activation.
CREATE OR REPLACE FUNCTION public.wf_record_notification_delivery(p_notification uuid, p_attempt integer, p_success boolean, p_safe_error text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare job public.wf_notification_outbox; outcome text;
begin
 if current_user<>'postgres' and session_user<>'postgres'
 and current_setting('role',true)<>'service_role'
 then raise exception 'Trusted notification worker only';end if;
 if p_notification is null or p_attempt is null or p_attempt<1 or p_success is null then
 raise exception 'Explicit notification result and attempt required' using errcode='22023';end if;
 select * into job from public.wf_notification_outbox where id=p_notification for update;
 if not found or job.state<>'retrying' or job.attempts is distinct from p_attempt
 then raise exception 'Notification attempt is stale or unclaimed';end if;
 if p_success then
  outcome:='sent';
  update public.wf_notification_outbox set state='sent',leased_at=null,sent_at=now()
  where id=job.id;
 elsif job.attempts>=5 then
  outcome:='failed';
  update public.wf_notification_outbox set state='failed',leased_at=null where id=job.id;
 else
  outcome:='retry_queued';
  update public.wf_notification_outbox set state='queued',leased_at=null,
  available_at=now()+(power(2,least(job.attempts,6))::integer*interval '1 minute')
  where id=job.id;
 end if;
 insert into public.wf_delivery_attempts(agency_id,notification_id,attempt_number,outcome,safe_error)
 values(job.agency_id,job.id,job.attempts,outcome,
 case when p_success then null else left(coalesce(p_safe_error,'Provider failure'),200) end);
 return outcome;
end $function$;
