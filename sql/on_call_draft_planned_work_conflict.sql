-- Preserve draft-only on-call scheduling and its one-per-day key.
CREATE OR REPLACE FUNCTION public.wf_schedule_set_on_call(p_agency uuid, p_draft uuid, p_day date, p_employee uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d wf_secure.patrol_schedule_drafts; m public.wf_members;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 perform pg_advisory_xact_lock(901736,1);
 select * into d from wf_secure.patrol_schedule_drafts where id=p_draft and agency_id=p_agency for update;
 if not found or p_day is null or p_day<d.starts_on or p_day>=d.ends_before then raise exception 'Draft date unavailable';end if;
 select x.* into m from public.wf_members x join public.staff_access s on s.user_id=x.user_id and s.enabled where x.agency_id=p_agency and x.user_id=p_employee and x.enabled and lower(x.division)='patrol' and x.rank in ('Officer','Corporal','Sergeant','Lieutenant');
 if not found or m.shift_name is null or lower(m.shift_name) not in ('alpha','bravo','charlie','delta') or exists(select 1 from wf_secure.rotation_days(d.anchor,p_day-1,p_day+1,d.alpha_week1,d.bravo_week1,d.swap_eight_weeks) r where lower(r.shift_name)=lower(m.shift_name) and r.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and r.ends_at>(p_day::timestamp at time zone 'America/Chicago')) then raise exception 'On-call requires a patrol employee with no scheduled work on that calendar day';end if;
 if exists(select 1 from public.wf_absences a where a.agency_id=p_agency and a.user_id=p_employee and a.approved and a.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and a.ends_at>(p_day::timestamp at time zone 'America/Chicago')) or exists(select 1 from public.wf_leave_requests a where a.agency_id=p_agency and a.employee_id=p_employee and a.status='approved' and a.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and a.ends_at>(p_day::timestamp at time zone 'America/Chicago')) then raise exception 'Approved absence conflicts';end if;
 -- Keep the existing no-scheduled-work rule consistent with other planned work.
 if exists(select 1 from public.wf_agencies g cross join lateral jsonb_to_recordset(wf_secure.work_hour_rows(g.id,p_employee)) w(b timestamptz,e timestamptz,category text,state text)
 where w.state='planned' and w.b<((p_day+1)::timestamp at time zone 'America/Chicago') and w.e>(p_day::timestamp at time zone 'America/Chicago')) then raise exception 'Existing planned work conflicts with on-call date';end if;
 insert into wf_secure.patrol_draft_on_call(draft_id,work_date,employee_id,assigned_by) values(d.id,p_day,p_employee,auth.uid()) on conflict(draft_id,work_date) do update set employee_id=excluded.employee_id,assigned_by=excluded.assigned_by,created_at=now();
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'patrol_schedule_draft',d.id,'on_call_set',jsonb_build_object('date',p_day,'employee_id',p_employee));
end $function$;
