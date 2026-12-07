-- Exclude legacy demo personnel from assigned-only policy visibility.
CREATE OR REPLACE FUNCTION wf_secure.wf_policy_library(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a uuid:=auth.uid(); records jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
 if a is null or not exists(
  select 1 from public.wf_members m
  join public.staff_access sa on sa.user_id=m.user_id and sa.enabled
  join public.wf_agencies g on g.id=m.agency_id and g.active
  where m.user_id=a and m.agency_id=p_agency and m.enabled
 ) then raise exception 'Agency authentication required' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',p.id,'number',p.policy_number,'title',p.title,'category',p.category,
  'version',v.version_label,'effective_at',v.effective_at,
  'acknowledgment_required',v.requires_acknowledgment,
  'acknowledgment_status',r.status
 ) order by p.policy_number,v.published_at desc),'[]'::jsonb)
 into records
 from public.wf_policy_documents p
 join public.wf_policy_versions v on v.policy_id=p.id and v.status='published'
 left join public.wf_personnel_directory employee on employee.agency_id=p_agency and employee.auth_user_id=a and employee.active and not employee.is_demo
 left join public.wf_policy_acknowledgment_requirements r on r.agency_id=p_agency and r.version_id=v.id and r.employee_id=employee.id and r.status in ('assigned','completed')
 where p.agency_id=p_agency and p.status='published'
 and (p.visibility='department' or r.id is not null);
 return records;
end $function$;
