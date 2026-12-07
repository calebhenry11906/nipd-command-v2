-- Match the existing protected staffing calculator's assigned-shift/department visibility.
CREATE OR REPLACE FUNCTION public.wf_staffing_readiness(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
 if auth.uid() is null or not exists (
   select 1 from public.wf_members m
   join public.wf_agencies g on g.id=m.agency_id and g.active
   join public.staff_access a on a.user_id=m.user_id and a.enabled
   where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled
 ) then raise exception 'Agency access denied' using errcode='42501'; end if;
 select jsonb_build_object(
  'authoritative',false,
  'alerts_enabled',false,
  'reason','Coverage cannot be certified until a complete, approved shift roster and leave/relief reconciliation are implemented.',
  'shifts',coalesce(jsonb_agg(jsonb_build_object(
   'shift_id',x.id,'shift_name',x.shift_name,
   'start',x.begins_at,'end',x.ends_at,
   'required',greatest(x.required_count,5),
   'assigned_active',x.active_count,
   'lieutenant_count',x.lt_count,'sergeant_count',x.sgt_count,
   'invalid_assignments',x.invalid_count,
   'roster_complete',false,
   'validation','Not certified: assignments, coverage, and approved absences require reconciliation'
  ) order by x.begins_at),'[]'::jsonb)
 ) into result
 from (
 select s.id,s.shift_name,s.begins_at,s.ends_at,s.required_count,
 count(distinct a.user_id) filter(where a.state='assigned' and m.enabled and sa.enabled) active_count,
 count(distinct a.user_id) filter(where a.state='assigned' and m.enabled and sa.enabled and m.rank='Lieutenant') lt_count,
 count(distinct a.user_id) filter(where a.state='assigned' and m.enabled and sa.enabled and m.rank='Sergeant') sgt_count,
 count(distinct a.id) filter(where a.id is not null and (m.user_id is null or not coalesce(m.enabled,false) or not coalesce(sa.enabled,false))) invalid_count
 from public.wf_shifts s
 left join public.wf_shift_assignments a on a.shift_id=s.id and a.agency_id=s.agency_id
 left join public.wf_members m on m.user_id=a.user_id and m.agency_id=s.agency_id
 left join public.staff_access sa on sa.user_id=a.user_id
 where s.agency_id=p_agency
 and exists(select 1 from public.wf_members viewer
 join public.wf_role_permissions rp on rp.role_name=viewer.rank
 where viewer.agency_id=p_agency and viewer.user_id=auth.uid() and viewer.enabled
 and ((rp.permission_key='staffing.read_department' and rp.max_scope='agency')
 or (rp.permission_key='staffing.read_assigned' and rp.max_scope='shift' and lower(viewer.division)='patrol' and viewer.shift_name=s.shift_name)))
 group by s.id,s.shift_name,s.begins_at,s.ends_at,s.required_count
 ) x;
 return result;
end $function$;
