-- Staging coverage eligibility uses reconciled work intervals. Certification gate remains unchanged.
CREATE OR REPLACE FUNCTION wf_secure.coverage_validate_assignment(p_volunteer uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; m public.wf_members; work jsonb; metrics jsonb;
begin
 select * into strict v from wf_secure.coverage_volunteers where id=p_volunteer;
 select * into strict o from wf_secure.coverage_opportunities where id=v.opportunity_id;
 select * into m from public.wf_members where agency_id=o.agency_id and user_id=v.employee_id and enabled;
 if not found or not exists(select 1 from public.wf_agencies where id=o.agency_id and active) or not exists(select 1 from public.staff_access where user_id=v.employee_id and enabled) or m.rank not in ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief') or (o.required_role<>'patrol' and m.rank<>o.required_role) then raise exception 'Employee qualification or account invalid';end if;
 if exists(select 1 from public.wf_absences z where z.user_id=v.employee_id and z.approved and z.begins_at<o.ends_at and z.ends_at>o.begins_at)
 or exists(select 1 from public.wf_leave_requests z where z.employee_id=v.employee_id and z.status='approved' and z.begins_at<o.ends_at and z.ends_at>o.begins_at) then raise exception 'Approved leave or training conflict';end if;
 -- Reconcile planned patrol with approved absences using the same report source,
 -- retaining worked history and cross-agency work for the continuous limit.
 select coalesce(jsonb_agg(x.row),'[]'::jsonb) into work
 from public.wf_agencies g
 cross join lateral jsonb_array_elements(wf_secure.work_hour_rows(g.id,v.employee_id)) x(row)
 where exists(select 1 from public.wf_members m2 where m2.agency_id=g.id and m2.user_id=v.employee_id)
    or exists(select 1 from public.wf_shift_assignments sa where sa.agency_id=g.id and sa.user_id=v.employee_id)
    or exists(select 1 from public.wf_details sd where sd.agency_id=g.id and sd.assigned_user=v.employee_id)
    or exists(select 1 from wf_secure.work_hour_entries wh where wh.agency_id=g.id and wh.employee_id=v.employee_id)
    or exists(select 1 from wf_secure.coverage_confirmed_assignments ca where ca.agency_id=g.id and ca.employee_id=v.employee_id);
 metrics:=wf_secure.coverage_work_math(o.begins_at,o.ends_at,work);
 if (metrics->>'conflict')::boolean then raise exception 'Overlapping assignment or security detail';end if;
 if (metrics->>'blocked')::boolean then raise exception 'Continuous work limit exceeded';end if;
 return metrics;
end $function$;
