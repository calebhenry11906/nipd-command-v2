-- Recheck the releasing supervisor's current appointment and take shared lock before parent/child locks.
CREATE OR REPLACE FUNCTION public.wf_coverage_decide_v2(p_volunteer uuid, p_approve boolean, p_reason text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; target public.wf_members; next_status text;
begin
 perform wf_secure.wf_require_aal2();
 perform pg_advisory_xact_lock(901736,1);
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
 perform wf_secure.coverage_finalize_assignment(v.id,p_reason); return 'confirmed';
 end if;
 update wf_secure.coverage_volunteers set status=next_status,releasing_approved_by=case when next_status='receiving' then auth.uid() else releasing_approved_by end where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(o.agency_id,auth.uid(),'coverage_volunteer',v.id,next_status,jsonb_build_object('reason',left(p_reason,500)));
 return next_status;
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.coverage_finalize_assignment(p_volunteer uuid, p_warning_reason text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v wf_secure.coverage_volunteers; o wf_secure.coverage_opportunities; metrics jsonb; actor uuid:=auth.uid();
begin
 perform wf_secure.wf_require_aal2();
 perform pg_advisory_xact_lock(901736,1);
 select x.* into o from wf_secure.coverage_opportunities x join wf_secure.coverage_volunteers y on y.opportunity_id=x.id where y.id=p_volunteer for update of x;
 if not found then raise exception 'Access denied' using errcode='42501';end if;
 select * into strict v from wf_secure.coverage_volunteers where id=p_volunteer for update;
 if actor is null or actor=v.employee_id or actor<>v.receiving_supervisor or v.status<>'receiving' or v.releasing_approved_by is distinct from v.releasing_supervisor or v.releasing_supervisor=actor
 or not exists(select 1 from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled join public.wf_role_permissions r on r.role_name=m.rank and r.permission_key='coverage.approve' join public.wf_shift_supervisors s on s.agency_id=m.agency_id and s.supervisor_id=m.user_id and s.shift_id=o.shift_id and s.enabled where m.agency_id=o.agency_id and m.user_id=actor and m.enabled)
 then raise exception 'Access denied' using errcode='42501';end if;
 if not exists(select 1 from public.wf_members target
 join public.wf_members releasing on releasing.agency_id=target.agency_id and releasing.user_id=target.supervisor_id and releasing.enabled
 join public.staff_access rs on rs.user_id=releasing.user_id and rs.enabled
 join public.staff_access ts on ts.user_id=target.user_id and ts.enabled
 join public.wf_role_permissions rp on rp.role_name=releasing.rank and rp.permission_key='coverage.approve'
 join public.wf_agencies g on g.id=target.agency_id and g.active
 where target.agency_id=o.agency_id and target.user_id=v.employee_id and target.enabled and target.supervisor_id=v.releasing_supervisor)
 then raise exception 'Current releasing supervisor authority required' using errcode='42501';end if;
 perform wf_secure.coverage_require_certified(o.agency_id);
 -- Shared employee key across opportunities; parent lock serializes capacity.
 perform pg_advisory_xact_lock(hashtextextended(v.employee_id::text,0));
 if o.status<>'open' or o.begins_at<=now() or (select count(*) from wf_secure.coverage_confirmed_assignments c join wf_secure.coverage_volunteers w on w.id=c.volunteer_id where w.opportunity_id=o.id)>=o.positions then raise exception 'No vacancy';end if;
 metrics:=wf_secure.coverage_validate_assignment(v.id);
 if (metrics->>'warning')::boolean and length(trim(coalesce(p_warning_reason,'')))<4 then raise exception '120-hour warning acknowledgment required';end if;
 insert into wf_secure.coverage_confirmed_assignments(volunteer_id,agency_id,shift_id,employee_id,begins_at,ends_at,approved_by,overtime_reason) values(v.id,o.agency_id,o.shift_id,v.employee_id,o.begins_at,o.ends_at,actor,case when (metrics->>'warning')::boolean then left(p_warning_reason,500) end);
 update wf_secure.coverage_volunteers set status='confirmed',receiving_approved_by=actor where id=v.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(o.agency_id,actor,'coverage_volunteer',v.id,'confirmed',metrics||jsonb_build_object('warning_reason',left(p_warning_reason,500)));
 insert into public.wf_notification_outbox(agency_id,event_key,recipient_id,category,subject,safe_body) values(o.agency_id,'coverage-v2-confirmed:'||v.id::text,v.employee_id,'coverage_decision','Coverage assignment confirmed','Sign in to review your assignment.') on conflict do nothing;
 return v.id;
end $function$;