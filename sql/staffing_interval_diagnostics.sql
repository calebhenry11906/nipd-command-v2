-- Read-only interval diagnostics; never certifies an incomplete roster.
create function wf_secure.staffing_interval_math(p_start timestamptz,p_end timestamptz,p_required integer,p_assignments jsonb,p_absences jsonb)
returns jsonb language sql stable security invoker set search_path='' as $$
with a as (select distinct x.employee,x.rank from jsonb_to_recordset(p_assignments) x(employee uuid,rank text)),
z as (select x.employee,greatest(x.begins,p_start) b,least(x.ends,p_end) e from jsonb_to_recordset(p_absences) x(employee uuid,begins timestamptz,ends timestamptz) where x.begins<p_end and x.ends>p_start and x.begins<x.ends and exists(select 1 from a where a.employee=x.employee)),
edges as (select p_start t union select p_end union select b from z union select e from z),
segments as (select t b,lead(t) over(order by t) e from edges),
counts as (select s.b,s.e,count(distinct a.employee)::int n,count(distinct a.employee) filter(where a.rank='Lieutenant')::int lt,count(distinct a.employee) filter(where a.rank='Sergeant')::int sgt from segments s left join a on not exists(select 1 from z where z.employee=a.employee and z.b<s.e and z.e>s.b) where s.e>s.b group by s.b,s.e),
gaps as (select *,greatest(0,p_required-n) shortage,greatest(0,1-lt) lieutenant,greatest(0,1-sgt) sergeant,extract(epoch from(e-b))/3600 hours from counts)
select jsonb_build_object('intervals',coalesce(jsonb_agg(jsonb_build_object('start',b,'end',e,'available',n,'shortage',shortage,'lieutenant_shortage',lieutenant,'sergeant_shortage',sergeant) order by b),'[]'::jsonb),'coverage_hours',coalesce(sum(shortage*hours),0),'lieutenant_hours',coalesce(sum(lieutenant*hours),0),'sergeant_hours',coalesce(sum(sergeant*hours),0),'qualified_coverage_hours',coalesce(sum(greatest(shortage,lieutenant+sergeant)*hours),0),'minimum_available',min(n)) from gaps;
$$;
revoke all on function wf_secure.staffing_interval_math(timestamptz,timestamptz,integer,jsonb,jsonb) from public,anon,authenticated,service_role;
create function public.wf_staffing_calculate(p_agency uuid,p_from timestamptz,p_to timestamptz)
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
 coalesce((select jsonb_agg(jsonb_build_object('employee',m.user_id,'rank',m.rank)) from public.wf_shift_assignments a join public.wf_members m on m.agency_id=a.agency_id and m.user_id=a.user_id and m.enabled join public.staff_access sa on sa.user_id=m.user_id and sa.enabled where a.agency_id=p_agency and a.shift_id=s.id and a.state='assigned' and m.rank in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief')),'[]'::jsonb),
 coalesce((select jsonb_agg(jsonb_build_object('employee',z.user_id,'begins',z.begins_at,'ends',z.ends_at)) from public.wf_absences z where z.agency_id=p_agency and z.approved and z.begins_at<s.ends_at and z.ends_at>s.begins_at),'[]'::jsonb)
 )) order by s.begins_at),'[]'::jsonb) into result from public.wf_shifts s where s.agency_id=p_agency and s.begins_at>=p_from and s.begins_at<p_to and s.ends_at>s.begins_at and (dept or (actor.shift_name=s.shift_name and lower(actor.division)='patrol'));
 return jsonb_build_object('authoritative',false,'alerts_enabled',false,'reason','Diagnostic only: rotation, roster completeness, temporary assignments, details and relief not reconciled','shifts',result);
end $$;
revoke all on function public.wf_staffing_calculate(uuid,timestamptz,timestamptz) from public,anon,authenticated,service_role;
grant execute on function public.wf_staffing_calculate(uuid,timestamptz,timestamptz) to authenticated;
