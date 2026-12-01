-- Staging-only coverage workflow. All operational writes fail closed until
-- authoritative scheduling and eligibility certification are implemented.
create table wf_secure.coverage_opportunities (
 id uuid primary key default gen_random_uuid(), agency_id uuid not null references public.wf_agencies(id),
 shift_id uuid not null references public.wf_shifts(id), begins_at timestamptz not null, ends_at timestamptz not null,
 required_role text not null check(required_role in ('patrol','Lieutenant','Sergeant')),
 positions integer not null check(positions between 1 and 50), created_by uuid not null,
 status text not null default 'open' check(status in ('open','canceled')), created_at timestamptz not null default now(),
 check(ends_at>begins_at)
);
create table wf_secure.coverage_volunteers (
 id uuid primary key default gen_random_uuid(), opportunity_id uuid not null references wf_secure.coverage_opportunities(id),
 employee_id uuid not null, releasing_supervisor uuid not null, receiving_supervisor uuid not null,
 status text not null default 'releasing' check(status in ('releasing','receiving','confirmed','denied','withdrawn','canceled')),
 releasing_approved_by uuid, receiving_approved_by uuid, created_at timestamptz not null default now(),
 unique(opportunity_id,employee_id),
 check(employee_id<>releasing_supervisor and employee_id<>receiving_supervisor and releasing_supervisor<>receiving_supervisor),
 check(releasing_approved_by is null or releasing_approved_by=releasing_supervisor),
 check(receiving_approved_by is null or receiving_approved_by=receiving_supervisor),
 check(status not in ('receiving','confirmed') or releasing_approved_by is not null),
 check(status<>'confirmed' or receiving_approved_by is not null)
);
alter table wf_secure.coverage_opportunities enable row level security;
alter table wf_secure.coverage_volunteers enable row level security;
revoke all on wf_secure.coverage_opportunities,wf_secure.coverage_volunteers from public,anon,authenticated,service_role;
create function wf_secure.coverage_require_certified(p_agency uuid) returns void language plpgsql security invoker set search_path='' as $$
begin
 -- Deliberately require the existing authoritative gate; no client override.
 if not coalesce((public.wf_staffing_readiness(p_agency)->>'authoritative')::boolean,false)
 or not coalesce((public.wf_staffing_readiness(p_agency)->>'alerts_enabled')::boolean,false) then
 raise exception 'Coverage locked until roster certification' using errcode='42501'; end if;
 -- A second independent gate prevents future roster activation from enabling
 -- incomplete work-hour/temporary-assignment reconciliation.
 raise exception 'Coverage locked until eligibility integration is certified' using errcode='42501';
end $$;
create function public.wf_coverage_publish(p_shift uuid,p_start timestamptz,p_end timestamptz,p_role text,p_positions integer) returns uuid
language plpgsql security definer set search_path='' as $$
declare sh public.wf_shifts; rid uuid;
begin
 perform wf_secure.wf_require_aal2();
 select * into sh from public.wf_shifts where id=p_shift for update;
 if not found or not exists(select 1 from public.wf_shift_supervisors v join public.wf_members m on m.agency_id=v.agency_id and m.user_id=v.supervisor_id join public.wf_role_permissions rp on rp.role_name=m.rank and rp.permission_key='coverage.approve' join public.staff_access sa on sa.user_id=m.user_id and sa.enabled join public.wf_agencies g on g.id=m.agency_id and g.active where v.agency_id=sh.agency_id and v.shift_id=sh.id and v.supervisor_id=auth.uid() and v.enabled and m.enabled) then raise exception 'Access denied' using errcode='42501';end if;
 perform wf_secure.coverage_require_certified(sh.agency_id);
 if p_start is null or p_end is null or p_start<sh.begins_at or p_end>sh.ends_at or p_start<=now() or p_end<=p_start then raise exception 'Invalid coverage interval';end if;
 if exists(select 1 from wf_secure.coverage_opportunities o where o.shift_id=sh.id and o.status='open' and o.begins_at<p_end and o.ends_at>p_start) then raise exception 'Overlapping opportunity requires reconciliation';end if;
 insert into wf_secure.coverage_opportunities(agency_id,shift_id,begins_at,ends_at,required_role,positions,created_by) values(sh.agency_id,sh.id,p_start,p_end,p_role,p_positions,auth.uid()) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action) values(sh.agency_id,auth.uid(),'coverage_opportunity',rid,'published');
 return rid;
end $$;
create function public.wf_coverage_volunteer(p_opportunity uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare o wf_secure.coverage_opportunities; m public.wf_members; receiver uuid; rid uuid;
begin
 perform wf_secure.wf_require_aal2();
 select * into o from wf_secure.coverage_opportunities where id=p_opportunity for update;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select * into m from public.wf_members where agency_id=o.agency_id and user_id=auth.uid() and enabled;
 if not found or not exists(select 1 from public.staff_access where user_id=auth.uid() and enabled) then raise exception 'Access denied' using errcode='42501';end if;
 perform wf_secure.coverage_require_certified(o.agency_id);
 if o.status<>'open' or o.begins_at<=now() or m.rank not in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief') or (o.required_role<>'patrol' and m.rank<>o.required_role) then raise exception 'Not eligible';end if;
 if (select count(*) from wf_secure.coverage_volunteers where opportunity_id=o.id and status='confirmed')>=o.positions then raise exception 'No vacancy';end if;
 select v.supervisor_id into receiver from public.wf_shift_supervisors v join public.wf_members s on s.agency_id=v.agency_id and s.user_id=v.supervisor_id and s.enabled join public.staff_access sa on sa.user_id=s.user_id and sa.enabled join public.wf_role_permissions rp on rp.role_name=s.rank and rp.permission_key='coverage.approve' where v.agency_id=o.agency_id and v.shift_id=o.shift_id and v.enabled and v.supervisor_id<>auth.uid() and v.supervisor_id<>m.supervisor_id order by v.supervisor_id limit 1;
 if receiver is null or m.supervisor_id is null then raise exception 'Two distinct supervisors required';end if;
 insert into wf_secure.coverage_volunteers(opportunity_id,employee_id,releasing_supervisor,receiving_supervisor) values(o.id,auth.uid(),m.supervisor_id,receiver) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action) values(o.agency_id,auth.uid(),'coverage_volunteer',rid,'submitted');
 return rid;
end $$;
create function public.wf_coverage_decide_v2(p_volunteer uuid,p_approve boolean,p_reason text default null) returns text language plpgsql security definer set search_path='' as $$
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
 raise exception 'Final assignment writer not certified' using errcode='42501';
 end if;
 update wf_secure.coverage_volunteers set status=next_status,releasing_approved_by=case when next_status='receiving' then auth.uid() else releasing_approved_by end where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(o.agency_id,auth.uid(),'coverage_volunteer',v.id,next_status,jsonb_build_object('reason',left(p_reason,500)));
 return next_status;
end $$;
revoke all on function wf_secure.coverage_require_certified(uuid) from public,anon,authenticated,service_role;
revoke all on function public.wf_coverage_publish(uuid,timestamptz,timestamptz,text,integer),public.wf_coverage_volunteer(uuid),public.wf_coverage_decide_v2(uuid,boolean,text) from public,anon,authenticated,service_role;
grant execute on function public.wf_coverage_publish(uuid,timestamptz,timestamptz,text,integer),public.wf_coverage_volunteer(uuid),public.wf_coverage_decide_v2(uuid,boolean,text) to authenticated;
-- Retire the legacy one-step approval entry points in staging.
revoke execute on function public.wf_request_coverage(uuid),public.wf_decide_coverage(uuid,boolean,text) from public,anon,authenticated,service_role;
