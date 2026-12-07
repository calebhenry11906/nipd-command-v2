-- Match server reporting boundaries to the existing Chicago calendar interface, including DST.
CREATE OR REPLACE FUNCTION public.wf_work_hours_acknowledge(p_agency uuid, p_employee uuid, p_start timestamp with time zone, p_end timestamp with time zone, p_reason text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare metrics jsonb; rid uuid;
begin
 perform wf_secure.work_hour_scope(p_agency,p_employee,true);
 if p_start is null or p_end is null or (p_start at time zone 'America/Chicago')::time<>time '00:00' or (p_end at time zone 'America/Chicago')::time<>time '00:00' or (p_end at time zone 'America/Chicago')::date-(p_start at time zone 'America/Chicago')::date<>14 then raise exception 'Invalid period';end if;
 if length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Reason required';end if;
 perform pg_advisory_xact_lock(901736,1);
 metrics:=wf_secure.work_hour_metrics(p_start,p_end,wf_secure.work_hour_rows(p_agency,p_employee));
 if not (metrics->>'warning')::boolean then raise exception 'No 120-hour warning';end if;
 insert into wf_secure.work_hour_acknowledgments(agency_id,employee_id,period_start,period_end,projected_hours,supervisor_id,reason) values(p_agency,p_employee,p_start,p_end,(metrics->>'projected_hours')::numeric,auth.uid(),p_reason) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'work_hour_acknowledgment',rid,'acknowledged',metrics);
 return rid;
end $function$;

CREATE OR REPLACE FUNCTION public.wf_work_hours_report(p_agency uuid, p_start timestamp with time zone, p_end timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor public.wf_members; result jsonb;
begin
 perform wf_secure.wf_require_aal2();
 if p_start is null or p_end is null or (p_start at time zone 'America/Chicago')::time<>time '00:00' or (p_end at time zone 'America/Chicago')::time<>time '00:00' or (p_end at time zone 'America/Chicago')::date-(p_start at time zone 'America/Chicago')::date<>14 then raise exception 'Select a 14-day reporting window';end if;
 select m.* into actor from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled join public.wf_agencies g on g.id=m.agency_id and g.active where m.agency_id=p_agency and m.user_id=auth.uid() and m.enabled;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('employee_id',m.user_id,'employee',s.display_label,'rank',m.rank,'metrics',wf_secure.work_hour_metrics(p_start,p_end,wf_secure.work_hour_rows(p_agency,m.user_id)),'acknowledgments',coalesce((select jsonb_agg(jsonb_build_object('hours',a.projected_hours,'created_at',a.created_at)) from wf_secure.work_hour_acknowledgments a where a.agency_id=p_agency and a.employee_id=m.user_id and a.period_start=p_start and a.period_end=p_end),'[]'::jsonb)) order by s.display_label),'[]'::jsonb) into result from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and (m.user_id=auth.uid() or exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_department' and r.max_scope='agency') or (actor.shift_name is not null and actor.shift_name=m.shift_name and actor.division=m.division and exists(select 1 from public.wf_role_permissions r where r.role_name=actor.rank and r.permission_key='staffing.read_assigned' and r.max_scope='shift')));
 return jsonb_build_object('authoritative',false,'activation_locked',true,'employees',result,'start',p_start,'end',p_end);
end $function$;