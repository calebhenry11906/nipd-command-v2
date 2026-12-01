-- Planning-only master schedule; never publishes operational assignments.
create table wf_secure.master_schedule_versions(
 id uuid primary key default gen_random_uuid(),agency_id uuid not null references public.wf_agencies(id),draft_id uuid not null references wf_secure.patrol_schedule_drafts(id),
 prior_id uuid references wf_secure.master_schedule_versions(id),anchor date not null,starts_on date not null,ends_before date not null,
 alpha_week1 boolean not null,bravo_week1 boolean not null,swap_eight_weeks boolean not null,
 state text not null default 'draft' check(state in ('draft','submitted','approved','published','rejected')),
 created_by uuid not null,created_at timestamptz not null default now(),reviewed_by uuid,reviewed_at timestamptz,published_at timestamptz,
 reason text not null check(length(trim(reason)) between 4 and 500),
 check(reviewed_by is null or reviewed_by<>created_by),check(state not in ('approved','published','rejected') or reviewed_by is not null),
 check(extract(isodow from anchor)=1),check(ends_before>starts_on and ends_before-starts_on<=56)
);
create table wf_secure.master_schedule_members(
 id uuid primary key default gen_random_uuid(),version_id uuid not null references wf_secure.master_schedule_versions(id),
 employee_id uuid not null,shift_name text not null check(shift_name in ('Alpha','Bravo','Charlie','Delta')),
 effective_from date not null,effective_to date not null,rank text not null,
 duty_role text not null check(duty_role in ('patrol','Lieutenant','Sergeant')),kind text not null check(kind in ('regular','temporary','acting')),
 reason text not null,check(effective_to>effective_from),unique(version_id,employee_id,effective_from)
);
create table wf_secure.master_schedule_publications(
 version_id uuid primary key references wf_secure.master_schedule_versions(id),agency_id uuid not null references public.wf_agencies(id),
 starts_on date not null,ends_before date not null,published_by uuid not null,published_at timestamptz not null default now(),snapshot jsonb not null
);
alter table wf_secure.master_schedule_versions enable row level security;
alter table wf_secure.master_schedule_members enable row level security;
alter table wf_secure.master_schedule_publications enable row level security;
revoke all on wf_secure.master_schedule_versions,wf_secure.master_schedule_members,wf_secure.master_schedule_publications from public,anon,authenticated,service_role;
create function public.wf_master_schedule_create(p_agency uuid,p_draft uuid,p_prior uuid,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare d wf_secure.patrol_schedule_drafts; v uuid;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 perform pg_advisory_xact_lock(901736,1);
 select * into d from wf_secure.patrol_schedule_drafts where id=p_draft and agency_id=p_agency;
 if not found then raise exception 'Draft unavailable' using errcode='42501';end if;
 if p_prior is not null and not exists(select 1 from wf_secure.master_schedule_versions where id=p_prior and agency_id=p_agency) then raise exception 'Prior version unavailable';end if;
 insert into wf_secure.master_schedule_versions(agency_id,draft_id,prior_id,anchor,starts_on,ends_before,alpha_week1,bravo_week1,swap_eight_weeks,created_by,reason) values(p_agency,d.id,p_prior,d.anchor,d.starts_on,d.ends_before,d.alpha_week1,d.bravo_week1,d.swap_eight_weeks,auth.uid(),p_reason) returning id into v;
 insert into wf_secure.master_schedule_members(version_id,employee_id,shift_name,effective_from,effective_to,rank,duty_role,kind,reason)
 select v,m.user_id,initcap(lower(m.shift_name)),d.starts_on,d.ends_before,m.rank,case when m.rank in ('Lieutenant','Sergeant') then m.rank else 'patrol' end,'regular','Initial roster snapshot' from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and lower(m.division)='patrol' and lower(m.shift_name) in ('alpha','bravo','charlie','delta') and m.rank in ('Officer','Corporal','Sergeant','Lieutenant');
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action) values(p_agency,auth.uid(),'master_schedule',v,'created');
 return v;
end $$;
create function public.wf_master_schedule_set_member(p_agency uuid,p_version uuid,p_employee uuid,p_shift text,p_from date,p_to date,p_role text,p_kind text,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare v wf_secure.master_schedule_versions; m public.wf_members; rid uuid; x wf_secure.master_schedule_members; expected_role text;
begin
 perform wf_secure.schedule_command_scope(p_agency);perform pg_advisory_xact_lock(901736,1);
 select * into v from wf_secure.master_schedule_versions where id=p_version and agency_id=p_agency and state='draft' and created_by=auth.uid() for update;
 if not found then raise exception 'Editable draft unavailable' using errcode='42501';end if;
 select a.* into m from public.wf_members a join public.staff_access s on s.user_id=a.user_id and s.enabled where a.agency_id=p_agency and a.user_id=p_employee and a.enabled and lower(a.division)='patrol' and a.rank in ('Officer','Corporal','Sergeant','Lieutenant');
 if not found or p_from is null or p_to is null or p_from<v.starts_on or p_to>v.ends_before or p_to<=p_from or length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Invalid assignment';end if;
 expected_role:=case when m.rank in ('Lieutenant','Sergeant') then m.rank else 'patrol' end;
 if p_kind='acting' then
 if p_role not in ('Lieutenant','Sergeant') then raise exception 'Invalid acting role';end if;
 elsif p_role is distinct from expected_role then raise exception 'Rank mismatch';end if;
 for x in select * from wf_secure.master_schedule_members where version_id=v.id and employee_id=p_employee and effective_from<p_to and effective_to>p_from for update loop
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'master_schedule',v.id,'assignment_replaced',to_jsonb(x));
 delete from wf_secure.master_schedule_members where id=x.id;
 if x.effective_from<p_from then insert into wf_secure.master_schedule_members(version_id,employee_id,shift_name,effective_from,effective_to,rank,duty_role,kind,reason) values(v.id,x.employee_id,x.shift_name,x.effective_from,p_from,x.rank,x.duty_role,x.kind,x.reason);end if;
 if x.effective_to>p_to then insert into wf_secure.master_schedule_members(version_id,employee_id,shift_name,effective_from,effective_to,rank,duty_role,kind,reason) values(v.id,x.employee_id,x.shift_name,p_to,x.effective_to,x.rank,x.duty_role,x.kind,x.reason);end if;
 end loop;
 insert into wf_secure.master_schedule_members(version_id,employee_id,shift_name,effective_from,effective_to,rank,duty_role,kind,reason) values(v.id,p_employee,p_shift,p_from,p_to,m.rank,p_role,p_kind,p_reason) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'master_schedule',v.id,'assignment_changed',jsonb_build_object('employee',p_employee,'from',p_from,'to',p_to,'reason',p_reason,'shift',p_shift,'role',p_role,'kind',p_kind));
 return rid;
end $$;
create function wf_secure.master_schedule_snapshot(p_version uuid) returns jsonb language sql stable security invoker set search_path='' as $$
with v as(select * from wf_secure.master_schedule_versions where id=p_version), shifts as(select r.* from v cross join lateral wf_secure.rotation_days(v.anchor,v.starts_on,v.ends_before,v.alpha_week1,v.bravo_week1,v.swap_eight_weeks) r),
assignments as(select m.id member_id,m.employee_id,m.duty_role,m.kind,m.rank,r.work_date,r.shift_name,r.begins_at,r.ends_at from shifts r join wf_secure.master_schedule_members m on m.version_id=p_version and m.shift_name=r.shift_name and r.work_date>=m.effective_from and r.work_date<m.effective_to),
absences as(select a.user_id employee_id,a.begins_at b,a.ends_at e from v join public.wf_absences a on a.agency_id=v.agency_id where a.approved union all select a.employee_id,a.begins_at,a.ends_at from v join public.wf_leave_requests a on a.agency_id=v.agency_id where a.status='approved'),
available as(select a.*,unnest(tstzmultirange(tstzrange(a.begins_at,a.ends_at,'[)'))-coalesce((select range_agg(tstzrange(z.b,z.e,'[)')) from absences z where z.employee_id=a.employee_id and z.e>z.b),'{}'::tstzmultirange)) span from assignments a),
conflicts as(select count(*) n from assignments a join assignments b on a.employee_id=b.employee_id and (a.work_date,a.shift_name,a.member_id)<(b.work_date,b.shift_name,b.member_id) and a.begins_at<b.ends_at and a.ends_at>b.begins_at),
hours as(select employee_id,sum(extract(epoch from(upper(span)-lower(span)))/3600) hours from available group by employee_id),
detail_conflicts as(select count(*) n from available a join v on true join public.wf_details d on d.agency_id=v.agency_id and d.assigned_user=a.employee_id and d.begins_at<upper(a.span) and d.ends_at>lower(a.span))
select jsonb_build_object('activation_locked',true,'authoritative',false,'version',p_version,'assignment_count',(select count(*) from assignments),'overlaps',(select n from conflicts),'detail_conflicts',(select n from detail_conflicts),'acting_unverified',(select count(*) from wf_secure.master_schedule_members where version_id=p_version and kind='acting'),'employees',coalesce((select jsonb_agg(jsonb_build_object('employee_id',employee_id,'projected_patrol_hours',hours)) from hours),'[]'::jsonb),'assignments',coalesce((select jsonb_agg(to_jsonb(a) order by work_date,shift_name,employee_id) from assignments a),'[]'::jsonb)) from v
$$;
create function public.wf_master_schedule_transition(p_agency uuid,p_version uuid,p_action text,p_reason text) returns text language plpgsql security definer set search_path='' as $$
declare v wf_secure.master_schedule_versions; snap jsonb; next_state text;
begin
 perform wf_secure.schedule_command_scope(p_agency);perform pg_advisory_xact_lock(901736,1);
 select * into v from wf_secure.master_schedule_versions where id=p_version and agency_id=p_agency for update;
 if not found then raise exception 'Version unavailable' using errcode='42501';end if;
 if length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Reason required';end if;
 if p_action='submit' and v.state='draft' and v.created_by=auth.uid() then next_state:='submitted';
 elsif p_action in ('approve','reject') and v.state='submitted' and v.created_by<>auth.uid() then next_state:=case when p_action='approve' then 'approved' else 'rejected' end;
 elsif p_action='publish' and v.state='approved' and v.reviewed_by=auth.uid() and v.created_by<>auth.uid() then next_state:='published';
 else raise exception 'Invalid transition or independent reviewer required' using errcode='42501';end if;
 if next_state in ('approved','published') then
 snap:=wf_secure.master_schedule_snapshot(v.id);
 if (snap->>'assignment_count')::int=0 or (snap->>'overlaps')::int>0 or (snap->>'detail_conflicts')::int>0 or (snap->>'acting_unverified')::int>0 then raise exception 'Unresolved schedule validation';end if;
 if exists(select 1 from wf_secure.master_schedule_members m where m.version_id=v.id and not exists(select 1 from public.wf_members a join public.staff_access s on s.user_id=a.user_id and s.enabled where a.agency_id=p_agency and a.user_id=m.employee_id and a.enabled and a.rank=m.rank and lower(a.division)='patrol')) then raise exception 'Roster changed';end if;
 end if;
 if next_state='published' then
 if exists(select 1 from wf_secure.master_schedule_publications p where p.agency_id=p_agency and p.starts_on<v.ends_before and p.ends_before>v.starts_on) then raise exception 'Overlapping published version; replacement workflow not certified';end if;
 insert into wf_secure.master_schedule_publications(version_id,agency_id,starts_on,ends_before,published_by,snapshot) values(v.id,p_agency,v.starts_on,v.ends_before,auth.uid(),snap);
 end if;
 update wf_secure.master_schedule_versions set state=next_state,reviewed_by=case when next_state in ('approved','rejected') then auth.uid() else reviewed_by end,reviewed_at=case when next_state in ('approved','rejected') then now() else reviewed_at end,published_at=case when next_state='published' then now() else published_at end where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'master_schedule',v.id,next_state,jsonb_build_object('reason',p_reason));
 return next_state;
end $$;
create function public.wf_master_schedule_read(p_agency uuid,p_version uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v wf_secure.master_schedule_versions; snap jsonb;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 select * into v from wf_secure.master_schedule_versions where id=p_version and agency_id=p_agency;
 if not found then raise exception 'Version unavailable' using errcode='42501';end if;
 if v.state='published' then select snapshot into snap from wf_secure.master_schedule_publications where version_id=v.id;else snap:=wf_secure.master_schedule_snapshot(v.id);end if;
 return jsonb_build_object('activation_locked',true,'version',to_jsonb(v),'snapshot',snap);
end $$;
revoke all on function wf_secure.master_schedule_snapshot(uuid) from public,anon,authenticated,service_role;
revoke all on function public.wf_master_schedule_create(uuid,uuid,uuid,text),public.wf_master_schedule_set_member(uuid,uuid,uuid,text,date,date,text,text,text),public.wf_master_schedule_transition(uuid,uuid,text,text),public.wf_master_schedule_read(uuid,uuid) from public,anon,authenticated,service_role;
grant execute on function public.wf_master_schedule_create(uuid,uuid,uuid,text),public.wf_master_schedule_set_member(uuid,uuid,uuid,text,date,date,text,text,text),public.wf_master_schedule_transition(uuid,uuid,text,text),public.wf_master_schedule_read(uuid,uuid) to authenticated;
