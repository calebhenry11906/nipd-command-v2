-- Read-only eligibility candidate. Does not claim, approve or reassign any detail.
CREATE FUNCTION wf_secure.detail_pickup_preflight_candidate(p_agency uuid,p_transfer uuid) RETURNS jsonb
 LANGUAGE plpgsql STABLE SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); t public.wf_detail_transfers%ROWTYPE; d public.wf_details%ROWTYPE; work jsonb; metrics jsonb;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.wf_agencies g ON g.id=m.agency_id AND g.active JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=a AND m.enabled AND m.rank IN ('Officer','Corporal','Sergeant','Lieutenant','Captain','Chief')) OR public.wf_has_permission(p_agency,'detail.transfer',a) IS DISTINCT FROM true THEN RAISE EXCEPTION 'Eligible agency employee required' USING ERRCODE='42501';END IF;
 SELECT * INTO t FROM public.wf_detail_transfers WHERE id=p_transfer AND agency_id=p_agency;
 IF NOT FOUND OR t.status<>'available' OR t.releasing_user=a OR t.receiving_user IS NOT NULL THEN RAISE EXCEPTION 'Detail unavailable' USING ERRCODE='42501';END IF;
 SELECT * INTO d FROM public.wf_details WHERE id=t.detail_id AND agency_id=p_agency;
 IF NOT FOUND OR d.assigned_user IS DISTINCT FROM t.releasing_user OR d.begins_at<=now() OR d.ends_at<=d.begins_at THEN RAISE EXCEPTION 'Original assignment unavailable' USING ERRCODE='42501';END IF;
 IF EXISTS(SELECT 1 FROM public.wf_absences z WHERE z.user_id=a AND z.approved AND z.begins_at<d.ends_at AND z.ends_at>d.begins_at) OR EXISTS(SELECT 1 FROM public.wf_leave_requests z WHERE z.employee_id=a AND z.status='approved' AND z.begins_at<d.ends_at AND z.ends_at>d.begins_at) THEN RAISE EXCEPTION 'Approved leave or training conflict';END IF;
 SELECT coalesce(jsonb_agg(x.row),'[]'::jsonb) INTO work FROM public.wf_agencies g
 CROSS JOIN LATERAL jsonb_array_elements(wf_secure.work_hour_rows(g.id,a)) x(row);
 metrics:=wf_secure.coverage_work_math(d.begins_at,d.ends_at,work);
 IF (metrics->>'conflict')::boolean THEN RAISE EXCEPTION 'Overlapping assignment or security detail';END IF;
 IF (metrics->>'blocked')::boolean THEN RAISE EXCEPTION 'Continuous work limit exceeded';END IF;
 RETURN metrics||jsonb_build_object('activation_locked',true,'approval_required',true);
END $f$;
REVOKE ALL ON FUNCTION wf_secure.detail_pickup_preflight_candidate(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;
-- Finalization must repeat eligibility under shared assignment lock and require both supervisors.
