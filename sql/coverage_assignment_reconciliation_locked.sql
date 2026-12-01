-- Serialize schedule writes across these tables, before any row is modified.
-- Global lock chosen conservatively for staging; callers may encounter retryable deadlocks
-- if existing procedures acquire row locks before reaching a write.
create function wf_secure.schedule_write_lock() returns trigger language plpgsql security invoker set search_path='' as $$
begin perform pg_advisory_xact_lock(901736,1); return null; end $$;
revoke all on function wf_secure.schedule_write_lock() from public,anon,authenticated,service_role;
create trigger wf_schedule_write_serial before insert or update or delete on public.wf_shift_assignments for each statement execute function wf_secure.schedule_write_lock();
create trigger wf_schedule_write_serial before insert or update or delete on public.wf_shifts for each statement execute function wf_secure.schedule_write_lock();
create trigger wf_schedule_write_serial before insert or update or delete on public.wf_absences for each statement execute function wf_secure.schedule_write_lock();
create trigger wf_schedule_write_serial before insert or update or delete on public.wf_leave_requests for each statement execute function wf_secure.schedule_write_lock();
create trigger wf_schedule_write_serial before insert or update or delete on public.wf_details for each statement execute function wf_secure.schedule_write_lock();
create trigger wf_schedule_write_serial before insert or update or delete on wf_secure.coverage_confirmed_assignments for each statement execute function wf_secure.schedule_write_lock();

create or replace function wf_secure.staffing_interval_math(p_start timestamptz,p_end timestamptz,p_required integer,p_assignments jsonb,p_absences jsonb)
returns jsonb language sql stable security invoker set search_path='' as $$
with a as (select distinct x.employee,x.rank,greatest(coalesce(x.begins,p_start),p_start) b,least(coalesce(x.ends,p_end),p_end) e from jsonb_to_recordset(p_assignments) x(employee uuid,rank text,begins timestamptz,ends timestamptz) where coalesce(x.begins,p_start)<p_end and coalesce(x.ends,p_end)>p_start and coalesce(x.begins,p_start)<coalesce(x.ends,p_end)),
z as (select x.employee,greatest(x.begins,p_start) b,least(x.ends,p_end) e from jsonb_to_recordset(p_absences) x(employee uuid,begins timestamptz,ends timestamptz) where x.begins<p_end and x.ends>p_start and x.begins<x.ends and exists(select 1 from a where a.employee=x.employee)),
edges as (select p_start t union select p_end union select b from z union select e from z union select b from a union select e from a),
segments as (select t b,lead(t) over(order by t) e from edges),
counts as (select s.b,s.e,count(distinct a.employee)::int n,count(distinct a.employee) filter(where a.rank='Lieutenant')::int lt,count(distinct a.employee) filter(where a.rank='Sergeant')::int sgt from segments s left join a on a.b<s.e and a.e>s.b and not exists(select 1 from z where z.employee=a.employee and z.b<s.e and z.e>s.b) where s.e>s.b group by s.b,s.e),
gaps as (select *,greatest(0,p_required-n) shortage,greatest(0,1-lt) lieutenant,greatest(0,1-sgt) sergeant,extract(epoch from(e-b))/3600 hours from counts)
select jsonb_build_object('intervals',coalesce(jsonb_agg(jsonb_build_object('start',b,'end',e,'available',n,'shortage',shortage,'lieutenant_shortage',lieutenant,'sergeant_shortage',sergeant) order by b),'[]'::jsonb),'coverage_hours',coalesce(sum(shortage*hours),0),'lieutenant_hours',coalesce(sum(lieutenant*hours),0),'sergeant_hours',coalesce(sum(sergeant*hours),0),'qualified_coverage_hours',coalesce(sum(greatest(shortage,lieutenant+sergeant)*hours),0),'minimum_available',min(n)) from gaps;
$$;
revoke all on function wf_secure.staffing_interval_math(timestamptz,timestamptz,integer,jsonb,jsonb) from public,anon,authenticated,service_role;

create or replace function public.wf_staffing_calculate(p_agency uuid,p_from timestamptz,p_to timestamptz)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor public.wf_members; dept boolean; result jsonb;
begin
 perform wf_secure.wf_require_aal2();
 select m.* into actor from public.wf_members m join public.wf_agencies g on g.id=m.agency_id and g.active join public.staff_access sa on sa.user_id=m.user_id and sa.enabled where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled;
 if not found then raise exception 'Access denied' using errcode='42501'; end if;
 select exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_department' and r.max_scope='agency') into dept;
 if not dept and not exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_assigned' and r.max_scope='shift') then raise exception 'Access denied' using errcode='42501'; end if;
 if p_from is null or p_to is null or p_to<=p_from or p_to-p_from>interval '32 days' then raise exception 'Invalid reporting range' using errcode='22023'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('shift_id',s.id,'shift_name',s.shift_name,'start',s.begins_at,'end',s.ends_at,'required',greatest(s.required_count,5),'diagnostics',wf_secure.staffing_interval_math(s.begins_at,s.ends_at,greatest(s.required_count,5),
 coalesce((select jsonb_agg(jsonb_build_object('employee',m.user_id,'rank',m.rank,'begins',a.b,'ends',a.e)) from (select a.user_id,a.agency_id,s.begins_at b,s.ends_at e from public.wf_shift_assignments a where a.agency_id=p_agency and a.shift_id=s.id and a.state='assigned' union all select c.employee_id,c.agency_id,c.begins_at,c.ends_at from wf_secure.coverage_confirmed_assignments c join wf_secure.coverage_volunteers v on v.id=c.volunteer_id and v.status='confirmed' where c.agency_id=p_agency and c.shift_id=s.id) a join public.wf_members m on m.agency_id=a.agency_id and m.user_id=a.user_id and m.enabled join public.staff_access sa on sa.user_id=m.user_id and sa.enabled where m.rank in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief')),'[]'::jsonb),
 coalesce((select jsonb_agg(jsonb_build_object('employee',z.user_id,'begins',z.begins_at,'ends',z.ends_at)) from (select user_id,begins_at,ends_at from public.wf_absences where agency_id=p_agency and approved union all select employee_id,begins_at,ends_at from public.wf_leave_requests where agency_id=p_agency and status='approved' union all select assigned_user,begins_at,ends_at from public.wf_details where agency_id=p_agency and assigned_user is not null) z where z.begins_at<s.ends_at and z.ends_at>s.begins_at),'[]'::jsonb)
 )) order by s.begins_at),'[]'::jsonb) into result from public.wf_shifts s where s.agency_id=p_agency and s.begins_at>=p_from and s.begins_at<p_to and s.ends_at>s.begins_at and (dept or (actor.shift_name=s.shift_name and lower(actor.division)='patrol'));
 return jsonb_build_object('authoritative',false,'alerts_enabled',false,'reason','Diagnostic only: rotation, roster completeness, temporary assignments, details and relief not reconciled','shifts',result);
end $$;
revoke all on function public.wf_staffing_calculate(uuid,timestamptz,timestamptz) from public,anon,authenticated,service_role;
grant execute on function public.wf_staffing_calculate(uuid,timestamptz,timestamptz) to authenticated;

create or replace function wf_secure.coverage_finalize_assignment(p_volunteer uuid,p_warning_reason text default null) returns uuid
language plpgsql security invoker set search_path='' as $$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; metrics jsonb; actor uuid:=auth.uid();
begin
 perform wf_secure.wf_require_aal2();
 perform pg_advisory_xact_lock(901736,1);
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

create or replace function public.wf_coverage_decide_v2(p_volunteer uuid,p_approve boolean,p_reason text default null) returns text language plpgsql security definer set search_path='' as $$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; target public.wf_members; next_status text;
begin
 perform wf_secure.wf_require_aal2();
 -- Lock parent before child for consistent ordering; serializes decisions per vacancy.
 select x.* into o from wf_secure.coverage_opportunities x join wf_secure.coverage_volunteers y on y.opportunity_id=x.id where y.id=p_volunteer for update of x;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select * into v from wf_secure.coverage_volunteers where id=p_volunteer for update;
 if auth.uid()=v.employee_id or v.status not in ('releasing','receiving') or not exists(select 1 from public.wf_members m join public.staff_access sa on sa.user_id=m.user_id and sa.enabled join public.wf_role_permissions rp on rp.role_name=m.rank and rp.permission_key='coverage.approve' join public.wf_agencies g on g.id=m.agency_id and g.active where m.agency_id=o.agency_id and m.user_id=auth.uid() and m.enabled) then raise exception 'Access denied' using errcode='42501';end if;
 select * into target from public.wf_members where agency_id=o.agency_id and user_id=v.employee_id and enabled;
 if not found or not exists(select 1 from public.staff_access where user_id=v.employee_id and enabled) then raise exception 'Access denied' using errcode='42501';end if;
 if v.status='releasing' and (auth.uid()<>v.releasing_supervisor or target.supervisor_id is distinct from auth.uid()) then raise exception 'Access denied' using errcode='42501';end if;
 if v.status='receiving' and (auth.uid()<>v.receiving_supervisor or not exists(select 1 from public.wf_shift_supervisors s where s.agency_id=o.agency_id and s.shift_id=o.shift_id and s.supervisor_id=auth.uid() and s.enabled)) then raise exception 'Access denied' using errcode='42501';end if;
 perform wf_secure.coverage_require_certified(o.agency_id);
 if p_approve is null or o.status<>'open' or o.begins_at<=now() then raise exception 'Invalid decision';end if;
 if not p_approve then
 if length(trim(coalesce(p_reason,'')))<4 then raise exception 'Reason required';end if;
 next_status:='denied';
 elsif v.status='releasing' then
 next_status:='receiving';
 else
 if (select count(*) from wf_secure.coverage_volunteers where opportunity_id=o.id and status='confirmed')>=o.positions then raise exception 'No vacancy';end if;
 -- No assignment writer until shared work-hour/overlap locking is implemented.
 perform wf_secure.coverage_finalize_assignment(v.id,p_reason); return 'confirmed';
 end if;
 update wf_secure.coverage_volunteers set status=next_status,releasing_approved_by=case when next_status='receiving' then auth.uid() else releasing_approved_by end where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(o.agency_id,auth.uid(),'coverage_volunteer',v.id,next_status,jsonb_build_object('reason',left(p_reason,500)));
 return next_status;
end $$;
