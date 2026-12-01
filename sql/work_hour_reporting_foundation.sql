-- Staging work-hour ledger; planned entries are not payroll records.
create table wf_secure.work_hour_entries(
 id uuid primary key default gen_random_uuid(),agency_id uuid not null references public.wf_agencies(id),
 employee_id uuid not null, category text not null check(category in ('patrol','overtime','security_detail','activated_on_call','training','division_assignment')),
 begins_at timestamptz not null,ends_at timestamptz not null, state text not null check(state in ('planned','worked')),
 entered_by uuid not null,created_at timestamptz not null default now(),
 check(ends_at>begins_at),unique(agency_id,employee_id,begins_at,ends_at,category,state)
);
create table wf_secure.work_hour_acknowledgments(
 id uuid primary key default gen_random_uuid(),agency_id uuid not null references public.wf_agencies(id),employee_id uuid not null,
 period_start timestamptz not null,period_end timestamptz not null,projected_hours numeric not null check(projected_hours>120),
 supervisor_id uuid not null,reason text not null check(length(trim(reason)) between 4 and 500),created_at timestamptz not null default now(),
 check(employee_id<>supervisor_id),check(period_end>period_start)
);
alter table wf_secure.work_hour_entries enable row level security;
alter table wf_secure.work_hour_acknowledgments enable row level security;
revoke all on wf_secure.work_hour_entries,wf_secure.work_hour_acknowledgments from public,anon,authenticated,service_role;
create trigger wf_work_hour_serial before insert or update or delete on wf_secure.work_hour_entries for each statement execute function wf_secure.schedule_write_lock();
create index work_hour_employee_time on wf_secure.work_hour_entries(employee_id,begins_at,ends_at);
create function wf_secure.work_hour_metrics(p_start timestamptz,p_end timestamptz,p_rows jsonb) returns jsonb language sql stable security invoker set search_path='' as $$
with rows as(select x.b,x.e,x.category,x.state from jsonb_to_recordset(p_rows) x(b timestamptz,e timestamptz,category text,state text) where x.e>x.b),
merged as(select unnest(range_agg(tstzrange(b,e,'[)'))) r from rows),
actual as(select unnest(range_agg(tstzrange(b,e,'[)'))) r from rows where state='worked'),
category_ranges as(select category,unnest(range_agg(tstzrange(greatest(b,p_start),least(e,p_end),'[)'))) r from rows where b<p_end and e>p_start group by category),
category_hours as(select category,sum(extract(epoch from(upper(r)-lower(r)))/3600) hours from category_ranges group by category),
totals as(select coalesce(sum(extract(epoch from(least(upper(r),p_end)-greatest(lower(r),p_start)))/3600) filter(where r && tstzrange(p_start,p_end,'[)')),0) projected,coalesce(max(extract(epoch from(upper(r)-lower(r)))/3600) filter(where r && tstzrange(p_start,p_end,'[)')),0) continuous from merged)
select jsonb_build_object('projected_hours',projected,'worked_hours',(select coalesce(sum(extract(epoch from(least(upper(r),p_end)-greatest(lower(r),p_start)))/3600) filter(where r && tstzrange(p_start,p_end,'[)')),0) from actual),'continuous_hours',continuous,'warning',projected>120,'blocked',continuous>18,'categories',coalesce((select jsonb_object_agg(category,hours) from category_hours),'{}'::jsonb)) from totals
$$;
create function wf_secure.work_hour_scope(p_agency uuid,p_employee uuid,p_ack boolean) returns void language plpgsql stable security invoker set search_path='' as $$
declare actor public.wf_members; target public.wf_members;
begin
 perform wf_secure.wf_require_aal2();
 select m.* into actor from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled join public.wf_agencies g on g.id=m.agency_id and g.active where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select m.* into target from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.user_id=p_employee and m.enabled;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 if p_ack then
 if auth.uid()=p_employee or not public.wf_has_permission(p_agency,'coverage.approve',p_employee) then raise exception 'Access denied' using errcode='42501';end if;
 elsif auth.uid()<>p_employee and not (exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_department' and r.max_scope='agency') or (actor.shift_name is not null and actor.shift_name=target.shift_name and actor.division=target.division and exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_assigned' and r.max_scope='shift'))) then raise exception 'Access denied' using errcode='42501';end if;
end $$;
create function wf_secure.work_hour_rows(p_agency uuid,p_employee uuid) returns jsonb language sql stable security invoker set search_path='' as $$
select coalesce(jsonb_agg(jsonb_build_object('b',b,'e',e,'category',category,'state',state)),'[]'::jsonb) from (
select s.begins_at b,s.ends_at e,'patrol'::text category,'planned'::text state from public.wf_shift_assignments a join public.wf_shifts s on s.id=a.shift_id and s.agency_id=a.agency_id where a.agency_id=p_agency and a.user_id=p_employee and a.state='assigned'
union all select d.begins_at,d.ends_at,'security_detail','planned' from public.wf_details d where d.agency_id=p_agency and d.assigned_user=p_employee
union all select c.begins_at,c.ends_at,'overtime','planned' from wf_secure.coverage_confirmed_assignments c join wf_secure.coverage_volunteers v on v.id=c.volunteer_id and v.status='confirmed' where c.agency_id=p_agency and c.employee_id=p_employee
union all select begins_at,ends_at,category,state from wf_secure.work_hour_entries where agency_id=p_agency and employee_id=p_employee
) w
$$;
create function public.wf_work_hours_report(p_agency uuid,p_start timestamptz,p_end timestamptz) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor public.wf_members; result jsonb;
begin
 perform wf_secure.wf_require_aal2();
 if p_start is null or p_end is null or p_end<=p_start or p_end-p_start not between interval '335 hours' and interval '337 hours' then raise exception 'Select a 14-day reporting window';end if;
 select m.* into actor from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled join public.wf_agencies g on g.id=m.agency_id and g.active where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('employee_id',m.user_id,'employee',s.display_label,'rank',m.rank,'metrics',wf_secure.work_hour_metrics(p_start,p_end,wf_secure.work_hour_rows(p_agency,m.user_id)),'acknowledgments',coalesce((select jsonb_agg(jsonb_build_object('hours',a.projected_hours,'created_at',a.created_at)) from wf_secure.work_hour_acknowledgments a where a.agency_id=p_agency and a.employee_id=m.user_id and a.period_start=p_start and a.period_end=p_end),'[]'::jsonb)) order by s.display_label),'[]'::jsonb) into result from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and (m.user_id=auth.uid() or exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_department' and r.max_scope='agency') or (actor.shift_name is not null and actor.shift_name=m.shift_name and actor.division=m.division and exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_assigned' and r.max_scope='shift')));
 return jsonb_build_object('authoritative',false,'activation_locked',true,'employees',result,'start',p_start,'end',p_end);
end $$;
create function public.wf_work_hours_acknowledge(p_agency uuid,p_employee uuid,p_start timestamptz,p_end timestamptz,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare metrics jsonb; rid uuid;
begin
 perform wf_secure.work_hour_scope(p_agency,p_employee,true);
 if p_start is null or p_end is null or p_end-p_start not between interval '335 hours' and interval '337 hours' then raise exception 'Invalid period';end if;
 if length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Reason required';end if;
 perform pg_advisory_xact_lock(901736,1);
 metrics:=wf_secure.work_hour_metrics(p_start,p_end,wf_secure.work_hour_rows(p_agency,p_employee));
 if not (metrics->>'warning')::boolean then raise exception 'No 120-hour warning';end if;
 insert into wf_secure.work_hour_acknowledgments(agency_id,employee_id,period_start,period_end,projected_hours,supervisor_id,reason) values(p_agency,p_employee,p_start,p_end,(metrics->>'projected_hours')::numeric,auth.uid(),p_reason) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'work_hour_acknowledgment',rid,'acknowledged',metrics);
 return rid;
end $$;
revoke all on function wf_secure.work_hour_metrics(timestamptz,timestamptz,jsonb),wf_secure.work_hour_scope(uuid,uuid,boolean),wf_secure.work_hour_rows(uuid,uuid) from public,anon,authenticated,service_role;
revoke all on function public.wf_work_hours_report(uuid,timestamptz,timestamptz),public.wf_work_hours_acknowledge(uuid,uuid,timestamptz,timestamptz,text) from public,anon,authenticated,service_role;
grant execute on function public.wf_work_hours_report(uuid,timestamptz,timestamptz),public.wf_work_hours_acknowledge(uuid,uuid,timestamptz,timestamptz,text) to authenticated;
