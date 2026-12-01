-- Draft schedule generator. No writes to operational shifts or assignments.
create function wf_secure.rotation_days(p_anchor date,p_from date,p_to date,p_alpha_week1 boolean,p_bravo_week1 boolean,p_swap boolean)
returns table(work_date date,shift_name text,begins_at timestamptz,ends_at timestamptz)
language sql stable security invoker set search_path='' as $$
with days as(select p_from+i d from generate_series(0,p_to-p_from-1) i),
pattern as(select d,mod(mod(d-p_anchor,14)+14,14) in (2,3,7,8,11,12,13) w,mod(mod(floor((d-p_anchor)/56.0)::int,2)+2,2)=1 flip from days),
teams as(select d, x.name, x.daytime <> (p_swap and flip) daytime from pattern cross join lateral (values ('Alpha',true,w=p_alpha_week1),('Charlie',true,w<>p_alpha_week1),('Bravo',false,w=p_bravo_week1),('Delta',false,w<>p_bravo_week1)) x(name,daytime,working) where x.working)
select d,name,(d+case when daytime then time '05:45' else time '17:45' end) at time zone 'America/Chicago', (d+case when daytime then time '17:45' else time '05:45' end+case when daytime then interval '0' else interval '1 day' end) at time zone 'America/Chicago' from teams order by d,name
$$;
create table wf_secure.patrol_schedule_drafts(
 id uuid primary key default gen_random_uuid(),agency_id uuid not null references public.wf_agencies(id),anchor date not null,
 starts_on date not null,ends_before date not null,alpha_week1 boolean not null,bravo_week1 boolean not null,swap_eight_weeks boolean not null,
 created_by uuid not null,created_at timestamptz not null default now(),check(extract(isodow from anchor)=1),check(ends_before>starts_on and ends_before-starts_on<=56)
);
create table wf_secure.patrol_draft_on_call(
 draft_id uuid not null references wf_secure.patrol_schedule_drafts(id),work_date date not null,employee_id uuid not null,assigned_by uuid not null,created_at timestamptz not null default now(),primary key(draft_id,work_date)
);
alter table wf_secure.patrol_schedule_drafts enable row level security;
alter table wf_secure.patrol_draft_on_call enable row level security;
revoke all on wf_secure.patrol_schedule_drafts,wf_secure.patrol_draft_on_call from public,anon,authenticated,service_role;
create function wf_secure.schedule_command_scope(p_agency uuid) returns void language plpgsql stable security invoker set search_path='' as $$
begin
 perform wf_secure.wf_require_aal2();
 if not exists(select 1 from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled join public.wf_agencies g on g.id=m.agency_id and g.active join public.wf_role_permissions r on r.role_name=m.rank and r.permission_key='staffing.read_department' and r.max_scope='agency' where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled and m.rank in ('Captain','Chief')) then raise exception 'Command schedule access required' using errcode='42501';end if;
end $$;
create function public.wf_schedule_create_draft(p_agency uuid,p_anchor date,p_from date,p_to date,p_alpha_week1 boolean,p_bravo_week1 boolean,p_swap boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare rid uuid;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 if p_anchor is null or p_from is null or p_to is null or extract(isodow from p_anchor)<>1 or p_to<=p_from or p_to-p_from>56 or p_alpha_week1 is null or p_bravo_week1 is null or p_swap is null then raise exception 'Invalid rotation settings';end if;
 insert into wf_secure.patrol_schedule_drafts(agency_id,anchor,starts_on,ends_before,alpha_week1,bravo_week1,swap_eight_weeks,created_by) values(p_agency,p_anchor,p_from,p_to,p_alpha_week1,p_bravo_week1,p_swap,auth.uid()) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action) values(p_agency,auth.uid(),'patrol_schedule_draft',rid,'created');
 return rid;
end $$;
create function public.wf_schedule_read_draft(p_agency uuid,p_draft uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare d wf_secure.patrol_schedule_drafts; result jsonb;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 select * into d from wf_secure.patrol_schedule_drafts where id=p_draft and agency_id=p_agency;
 if not found then raise exception 'Draft unavailable' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('date',r.work_date,'shift',r.shift_name,'start',r.begins_at,'end',r.ends_at,'required',greatest(g.minimum_staff,5),'diagnostics',wf_secure.staffing_interval_math(r.begins_at,r.ends_at,greatest(g.minimum_staff,5),
 coalesce((select jsonb_agg(jsonb_build_object('employee',m.user_id,'rank',m.rank)) from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and lower(m.division)='patrol' and lower(m.shift_name)=lower(r.shift_name) and m.rank in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief')),'[]'::jsonb),
 coalesce((select jsonb_agg(jsonb_build_object('employee',z.user_id,'begins',z.b,'ends',z.e)) from (select user_id,begins_at b,ends_at e from public.wf_absences where agency_id=p_agency and approved union all select employee_id,begins_at,ends_at from public.wf_leave_requests where agency_id=p_agency and status='approved' union all select assigned_user,begins_at,ends_at from public.wf_details where agency_id=p_agency and assigned_user is not null) z where z.b<r.ends_at and z.e>r.begins_at),'[]'::jsonb)) ) order by r.work_date,r.shift_name),'[]'::jsonb) into result from wf_secure.rotation_days(d.anchor,d.starts_on,d.ends_before,d.alpha_week1,d.bravo_week1,d.swap_eight_weeks) r join public.wf_agencies g on g.id=p_agency;
 return jsonb_build_object('activation_locked',true,'authoritative',false,'draft',d.id,'shifts',result,'on_call',coalesce((select jsonb_agg(jsonb_build_object('date',o.work_date,'employee',s.display_label)) from wf_secure.patrol_draft_on_call o join public.staff_access s on s.user_id=o.employee_id and s.enabled where o.draft_id=d.id),'[]'::jsonb));
end $$;
create function public.wf_schedule_set_on_call(p_agency uuid,p_draft uuid,p_day date,p_employee uuid) returns void language plpgsql security definer set search_path='' as $$
declare d wf_secure.patrol_schedule_drafts; m public.wf_members;
begin
 perform wf_secure.schedule_command_scope(p_agency);
 select * into d from wf_secure.patrol_schedule_drafts where id=p_draft and agency_id=p_agency for update;
 if not found or p_day is null or p_day<d.starts_on or p_day>=d.ends_before then raise exception 'Draft date unavailable';end if;
 select x.* into m from public.wf_members x join public.staff_access s on s.user_id=x.user_id and s.enabled where x.agency_id=p_agency and x.user_id=p_employee and x.enabled and lower(x.division)='patrol' and x.rank in ('Officer','Corporal','Sergeant','Lieutenant');
 if not found or m.shift_name is null or lower(m.shift_name) not in ('alpha','bravo','charlie','delta') or exists(select 1 from wf_secure.rotation_days(d.anchor,p_day-1,p_day+1,d.alpha_week1,d.bravo_week1,d.swap_eight_weeks) r where lower(r.shift_name)=lower(m.shift_name) and r.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and r.ends_at>(p_day::timestamp at time zone 'America/Chicago')) then raise exception 'On-call requires a patrol employee with no scheduled work on that calendar day';end if;
 if exists(select 1 from public.wf_absences a where a.agency_id=p_agency and a.user_id=p_employee and a.approved and a.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and a.ends_at>(p_day::timestamp at time zone 'America/Chicago')) or exists(select 1 from public.wf_leave_requests a where a.agency_id=p_agency and a.employee_id=p_employee and a.status='approved' and a.begins_at<((p_day+1)::timestamp at time zone 'America/Chicago') and a.ends_at>(p_day::timestamp at time zone 'America/Chicago')) then raise exception 'Approved absence conflicts';end if;
 insert into wf_secure.patrol_draft_on_call(draft_id,work_date,employee_id,assigned_by) values(d.id,p_day,p_employee,auth.uid()) on conflict(draft_id,work_date) do update set employee_id=excluded.employee_id,assigned_by=excluded.assigned_by,created_at=now();
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'patrol_schedule_draft',d.id,'on_call_set',jsonb_build_object('date',p_day,'employee_id',p_employee));
end $$;
revoke all on function wf_secure.rotation_days(date,date,date,boolean,boolean,boolean),wf_secure.schedule_command_scope(uuid) from public,anon,authenticated,service_role;
revoke all on function public.wf_schedule_create_draft(uuid,date,date,date,boolean,boolean,boolean),public.wf_schedule_read_draft(uuid,uuid),public.wf_schedule_set_on_call(uuid,uuid,date,uuid) from public,anon,authenticated,service_role;
grant execute on function public.wf_schedule_create_draft(uuid,date,date,date,boolean,boolean,boolean),public.wf_schedule_read_draft(uuid,uuid),public.wf_schedule_set_on_call(uuid,uuid,date,uuid) to authenticated;
