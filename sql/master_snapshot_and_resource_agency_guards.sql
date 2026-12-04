-- Preserve approved planning snapshot; no operational publication or activation.
alter table wf_secure.master_schedule_versions add column if not exists approved_snapshot jsonb;
CREATE OR REPLACE FUNCTION wf_secure.master_schedule_snapshot(p_version uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
with v as(select * from wf_secure.master_schedule_versions where id=p_version), shifts as(select r.* from v cross join lateral wf_secure.rotation_days(v.anchor,v.starts_on,v.ends_before,v.alpha_week1,v.bravo_week1,v.swap_eight_weeks) r),
assignments as(select m.id member_id,m.employee_id,m.duty_role,m.kind,m.rank,r.work_date,r.shift_name,r.begins_at,r.ends_at from shifts r join wf_secure.master_schedule_members m on m.version_id=p_version and m.shift_name=r.shift_name and r.work_date>=m.effective_from and r.work_date<m.effective_to),
absences as(select a.user_id employee_id,a.begins_at b,a.ends_at e from v join public.wf_absences a on a.agency_id=v.agency_id where a.approved union all select a.employee_id,a.begins_at,a.ends_at from v join public.wf_leave_requests a on a.agency_id=v.agency_id where a.status='approved'),
available as(select a.*,unnest(tstzmultirange(tstzrange(a.begins_at,a.ends_at,'[)'))-coalesce((select range_agg(tstzrange(z.b,z.e,'[)')) from absences z where z.employee_id=a.employee_id and z.e>z.b),'{}'::tstzmultirange)) span from assignments a),
conflicts as(select count(*) n from assignments a join assignments b on a.employee_id=b.employee_id and (a.work_date,a.shift_name,a.member_id)<(b.work_date,b.shift_name,b.member_id) and a.begins_at<b.ends_at and a.ends_at>b.begins_at),
hours as(select employee_id,sum(extract(epoch from(upper(span)-lower(span)))/3600) hours from available group by employee_id),
detail_conflicts as(select count(*) n from available a join v on true join public.wf_details d on d.agency_id=v.agency_id and d.assigned_user=a.employee_id and d.begins_at<upper(a.span) and d.ends_at>lower(a.span))
select jsonb_build_object('activation_locked',true,'authoritative',false,'version',p_version,'assignment_count',(select count(*) from assignments),'overlaps',(select n from conflicts),'detail_conflicts',(select n from detail_conflicts),'acting_unverified',(select count(*) from wf_secure.master_schedule_members where version_id=p_version and kind='acting'),'employees',coalesce((select jsonb_agg(jsonb_build_object('employee_id',employee_id,'projected_patrol_hours',hours) order by employee_id) from hours),'[]'::jsonb),'available_intervals',coalesce((select jsonb_agg(jsonb_build_object('member_id',member_id,'employee_id',employee_id,'work_date',work_date,'shift_name',shift_name,'start',lower(span),'end',upper(span)) order by work_date,shift_name,employee_id,member_id,lower(span)) from available),'[]'::jsonb),'assignments',coalesce((select jsonb_agg(to_jsonb(a) order by work_date,shift_name,employee_id,member_id) from assignments a),'[]'::jsonb)) from v
$function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_directory_list(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare output jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
 if auth.uid() is null or not exists (
 select 1 from public.wf_members m
 join public.staff_access a on a.user_id=m.user_id and a.enabled
 join public.wf_agencies g on g.id=m.agency_id and g.active
 where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled
 ) then raise exception 'Agency access denied' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
 'id',d.id,'name',d.full_name,'rank',d.rank,'rcn',d.rcn,
 'division',d.division,'unit',d.unit_name,'directory_phone',d.directory_phone,
 'supervisor_name',sp.full_name,'supervisor_person_id',d.supervisor_person_id,'is_demo',d.is_demo,
 'assignments',(select coalesce(jsonb_agg(a.unit_name order by a.primary_assignment desc,a.unit_name),'[]'::jsonb)
 from public.wf_personnel_unit_assignments a where a.agency_id=p_agency and a.person_id=d.id)
 ) order by d.is_demo,d.rcn::integer nulls last,d.full_name),'[]'::jsonb) into output
 from public.wf_personnel_directory d left join public.wf_personnel_directory sp on sp.id=d.supervisor_person_id and sp.agency_id=d.agency_id and sp.active
 where d.agency_id=p_agency and d.active;
 return output;
end $function$;

CREATE OR REPLACE FUNCTION public.wf_master_schedule_transition(p_agency uuid, p_version uuid, p_action text, p_reason text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
 if v.approved_snapshot is null or snap is distinct from v.approved_snapshot then raise exception 'Planning snapshot changed since independent approval; create and review a new version';end if;
 if exists(select 1 from wf_secure.master_schedule_publications p where p.agency_id=p_agency and p.starts_on<v.ends_before and p.ends_before>v.starts_on) then raise exception 'Overlapping published version; replacement workflow not certified';end if;
 insert into wf_secure.master_schedule_publications(version_id,agency_id,starts_on,ends_before,published_by,snapshot) values(v.id,p_agency,v.starts_on,v.ends_before,auth.uid(),snap);
 end if;
 update wf_secure.master_schedule_versions set state=next_state,approved_snapshot=case when next_state='approved' then snap else approved_snapshot end,reviewed_by=case when next_state in ('approved','rejected') then auth.uid() else reviewed_by end,reviewed_at=case when next_state in ('approved','rejected') then now() else reviewed_at end,published_at=case when next_state='published' then now() else published_at end where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'master_schedule',v.id,next_state,jsonb_build_object('reason',p_reason));
 return next_state;
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_my_requests_summary(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare viewer uuid:=auth.uid(); result jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
if viewer is null or not exists(select 1 from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled join public.wf_agencies g on g.id=m.agency_id and g.active where m.agency_id=p_agency and m.user_id=viewer and m.enabled) then raise exception 'Unauthorized' using errcode='42501';end if;
with requests as (
select id,created_at,updated_at,'Leave & Training'::text source,kind::text kind,status::text status
from public.wf_leave_requests where agency_id=p_agency and employee_id=viewer
union all
select id,created_at,updated_at,'Shift Assignment','Shift Transfer',status::text
from public.wf_transfer_requests where agency_id=p_agency and (releasing_user=viewer or receiving_user=viewer)
union all
select id,created_at,coalesce(decided_at,created_at),'Shift Assignment','Coverage Pickup',status::text
from public.wf_coverage_requests where agency_id=p_agency and employee_id=viewer
union all
select id,created_at,created_at,'Security Details','Detail Transfer',status::text
from public.wf_detail_transfers where agency_id=p_agency and (releasing_user=viewer or receiving_user=viewer)
)
select coalesce(jsonb_agg(jsonb_build_object('id',id,'source',source,'kind',kind,'status',status,'created_at',created_at,'updated_at',updated_at) order by updated_at desc),'[]'::jsonb) into result from requests;
return result;
end $function$;