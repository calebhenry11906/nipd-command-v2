-- Private transaction primitives. Operational certification gate remains unchanged.
create table wf_secure.coverage_confirmed_assignments(
 volunteer_id uuid primary key references wf_secure.coverage_volunteers(id),
 agency_id uuid not null references public.wf_agencies(id),
 shift_id uuid not null references public.wf_shifts(id),
 employee_id uuid not null,
 begins_at timestamptz not null,ends_at timestamptz not null,
 approved_by uuid not null, approved_at timestamptz not null default now(),
 overtime_reason text,
 check(ends_at>begins_at)
);
alter table wf_secure.coverage_confirmed_assignments enable row level security;
revoke all on wf_secure.coverage_confirmed_assignments from public,anon,authenticated,service_role;
create index coverage_confirmed_employee_time on wf_secure.coverage_confirmed_assignments(employee_id,begins_at,ends_at);
-- Union ranges to avoid double counting; adjacent work is continuous.
create function wf_secure.coverage_work_math(p_start timestamptz,p_end timestamptz,p_work jsonb)
returns jsonb language sql stable security invoker set search_path='' as $$
with work as (
 select x.b,x.e from jsonb_to_recordset(p_work) x(b timestamptz,e timestamptz) where x.e>x.b
), all_work as (
 select b,e from work union all select p_start,p_end
), merged as (
 select unnest(range_agg(tstzrange(b,e,'[)'))) r from all_work
), metrics as (
 select coalesce(max(extract(epoch from(upper(r)-lower(r)))/3600) filter(where r && tstzrange(p_start,p_end,'[)')),0) continuous,
 coalesce(sum(extract(epoch from(least(upper(r),p_end)-greatest(lower(r),p_end-interval '336 hours')))/3600) filter(where r && tstzrange(p_end-interval '336 hours',p_end,'[)')),0) period_hours from merged
)
select jsonb_build_object('conflict',exists(select 1 from work where b<p_end and e>p_start),'continuous_hours',continuous,'period_hours',period_hours,'blocked',continuous>18,'warning',period_hours>120) from metrics;
$$;
create function wf_secure.coverage_validate_assignment(p_volunteer uuid) returns jsonb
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
 ) x;
 metrics:=wf_secure.coverage_work_math(o.begins_at,o.ends_at,work);
 if (metrics->>'conflict')::boolean then raise exception 'Overlapping assignment or security detail';end if;
 if (metrics->>'blocked')::boolean then raise exception 'Continuous work limit exceeded';end if;
 return metrics;
end $$;
create function wf_secure.coverage_finalize_assignment(p_volunteer uuid,p_warning_reason text default null) returns uuid
language plpgsql security invoker set search_path='' as $$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; metrics jsonb; actor uuid:=auth.uid();
begin
 perform wf_secure.wf_require_aal2();
 select x.* into o from wf_secure.coverage_opportunities x join wf_secure.coverage_volunteers y on y.opportunity_id=x.id where y.id=p_volunteer for update of x;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select * into strict v from wf_secure.coverage_volunteers where id=p_volunteer for update;
 if actor is null or actor=v.employee_id or actor<>v.receiving_supervisor or v.status<>'receiving' or v.releasing_approved_by is distinct from v.releasing_supervisor or v.releasing_supervisor=actor
 or not exists(select 1 from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled join public.wf_role_permissions r on r.role_name=m.rank and r.permission_key='coverage.approve' join public.wf_shift_supervisors s on s.agency_id=m.agency_id and s.supervisor_id=m.user_id and s.shift_id=o.shift_id and s.enabled where m.agency_id=o.agency_id and m.user_id=actor and m.enabled)
 then raise exception 'Access denied' using errcode='42501';end if;
 perform wf_secure.coverage_require_certified(o.agency_id);
 -- Shared employee key across opportunities; parent lock serializes capacity.
 perform pg_advisory_xact_lock(hashtextextended(v.employee_id::text,0));
 if o.status<>'open' or o.begins_at<=now() or (select count(*) from wf_secure.coverage_confirmed_assignments c join wf_secure.coverage_volunteers w on w.id=c.volunteer_id where w.opportunity_id=o.id)>=o.positions then raise exception 'No vacancy';end if;
 metrics:=wf_secure.coverage_validate_assignment(v.id);
 if (metrics->>'warning')::boolean and length(trim(coalesce(p_warning_reason,'')))<4 then raise exception '120-hour warning acknowledgment required';end if;
 insert into wf_secure.coverage_confirmed_assignments(volunteer_id,agency_id,shift_id,employee_id,begins_at,ends_at,approved_by,overtime_reason) values(v.id,o.agency_id,o.shift_id,v.employee_id,o.begins_at,o.ends_at,actor,case when (metrics->>'warning')::boolean then left(p_warning_reason,500) end);
 update wf_secure.coverage_volunteers set status='confirmed',receiving_approved_by=actor where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(o.agency_id,actor,'coverage_volunteer',v.id,'confirmed',metrics||jsonb_build_object('warning_reason',left(p_warning_reason,500)));
 insert into public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body) values(o.agency_id,'coverage-v2-confirmed:'||v.id::text,v.employee_id,'coverage_decision','Coverage assignment confirmed','Sign in to review your assignment.') on conflict do nothing;
 return v.id;
end $$;
revoke all on function wf_secure.coverage_work_math(timestamptz,timestamptz,jsonb),wf_secure.coverage_validate_assignment(uuid),wf_secure.coverage_finalize_assignment(uuid,text) from public,anon,authenticated,service_role;
