-- Reconcile planned patrol with approved absences; preserve actual worked evidence.
create or replace function wf_secure.work_hour_rows(p_agency uuid,p_employee uuid) returns jsonb language sql stable security invoker set search_path='' as $$
with absences as (
 select coalesce(range_agg(tstzrange(b,e,'[)')),'{}'::tstzmultirange) r from (
 select begins_at b,ends_at e from public.wf_absences where agency_id=p_agency and user_id=p_employee and approved
 union all select begins_at,ends_at from public.wf_leave_requests where agency_id=p_agency and employee_id=p_employee and status='approved'
 ) z where e>b
), patrol as (
 select unnest(tstzmultirange(tstzrange(s.begins_at,s.ends_at,'[)'))-z.r) r from public.wf_shift_assignments a join public.wf_shifts s on s.id=a.shift_id and s.agency_id=a.agency_id cross join absences z where a.agency_id=p_agency and a.user_id=p_employee and a.state='assigned' and s.ends_at>s.begins_at
)
select coalesce(jsonb_agg(jsonb_build_object('b',b,'e',e,'category',category,'state',state)),'[]'::jsonb) from (
select lower(r) b,upper(r) e,'patrol'::text category,'planned'::text state from patrol
union all select d.begins_at,d.ends_at,'security_detail','planned' from public.wf_details d where d.agency_id=p_agency and d.assigned_user=p_employee
union all select c.begins_at,c.ends_at,'overtime','planned' from wf_secure.coverage_confirmed_assignments c join wf_secure.coverage_volunteers v on v.id=c.volunteer_id and v.status='confirmed' where c.agency_id=p_agency and c.employee_id=p_employee
union all select begins_at,ends_at,category,state from wf_secure.work_hour_entries where agency_id=p_agency and employee_id=p_employee and superseded_at is null
) w $$;
create or replace function wf_secure.coverage_validate_assignment(p_volunteer uuid) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; m public.wf_members; work jsonb; metrics jsonb;
begin
 select * into strict v from wf_secure.coverage_volunteers where id=p_volunteer;
 select * into strict o from wf_secure.coverage_opportunities where id=v.opportunity_id;
 select * into m from public.wf_members where agency_id=o.agency_id and user_id=v.employee_id and enabled;
 if not found or not exists(select 1 from public.staff_access where user_id=v.employee_id and enabled) or m.rank not in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief') or (o.required_role<>'patrol' and m.rank<>o.required_role) then raise exception 'Employee qualification or account invalid';end if;
 if exists(select 1 from public.wf_absences z where z.user_id=v.employee_id and z.approved and z.begins_at<o.ends_at and z.ends_at>o.begins_at)
 or exists(select 1 from public.wf_leave_requests z where z.employee_id=v.employee_id and z.status='approved' and z.begins_at<o.ends_at and z.ends_at>o.begins_at) then raise exception 'Approved leave or training conflict';end if;
 select coalesce(jsonb_agg(jsonb_build_object('b',b,'e',e)),'[]'::jsonb) into work from (
 select s.begins_at b,s.ends_at e from public.wf_shift_assignments a join public.wf_shifts s on s.id=a.shift_id and s.agency_id=a.agency_id where a.user_id=v.employee_id and a.state='assigned'
 union all select d.begins_at,d.ends_at from public.wf_details d where d.assigned_user=v.employee_id
 union all select c.begins_at,c.ends_at from wf_secure.coverage_confirmed_assignments c where c.employee_id=v.employee_id
  union all select w.begins_at,w.ends_at from wf_secure.work_hour_entries w where w.employee_id=v.employee_id and w.superseded_at is null
 ) x;
 metrics:=wf_secure.coverage_work_math(o.begins_at,o.ends_at,work);
 if (metrics->>'conflict')::boolean then raise exception 'Overlapping assignment or security detail';end if;
 if (metrics->>'blocked')::boolean then raise exception 'Continuous work limit exceeded';end if;
 return metrics;
end $$;
