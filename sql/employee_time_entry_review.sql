-- Staging time-entry review. Actual hours are historical facts, never rejected merely
-- because an employee exceeded a scheduling limit. Future coverage remains locked.
create table wf_secure.time_entry_requests(
 id uuid primary key default gen_random_uuid(),agency_id uuid not null references public.wf_agencies(id),
 employee_id uuid not null,submitted_by uuid not null,
 category text not null check(category in ('patrol','overtime','security_detail','activated_on_call','training','division_assignment')),
 begins_at timestamptz not null,ends_at timestamptz not null,
 reason text not null check(length(trim(reason)) between 4 and 500),
 status text not null default 'pending' check(status in ('pending','approved','denied','superseded')),
 correction_of uuid references wf_secure.time_entry_requests(id),ledger_id uuid references wf_secure.work_hour_entries(id),
 reviewed_by uuid,reviewed_at timestamptz,review_reason text,created_at timestamptz not null default now(),
 check(ends_at>begins_at),check(reviewed_by is null or (reviewed_by<>employee_id and reviewed_by<>submitted_by)),
 check(status not in ('approved','superseded') or ledger_id is not null)
);
create unique index time_entry_pending_correction on wf_secure.time_entry_requests(correction_of) where status='pending' and correction_of is not null;
create unique index time_entry_active_exact on wf_secure.time_entry_requests(agency_id,employee_id,begins_at,ends_at,category) where status in ('pending','approved');
alter table wf_secure.time_entry_requests enable row level security;
revoke all on wf_secure.time_entry_requests from public,anon,authenticated,service_role;
-- Keep historical ledger rows; mark superseded records instead of deleting them.
alter table wf_secure.work_hour_entries add column superseded_at timestamptz;
create function public.wf_time_entry_submit(p_agency uuid,p_employee uuid,p_category text,p_start timestamptz,p_end timestamptz,p_reason text,p_correction uuid default null) returns uuid
language plpgsql security definer set search_path='' as $$
declare old_request wf_secure.time_entry_requests; rid uuid;
begin
 perform wf_secure.work_hour_scope(p_agency,p_employee,auth.uid() is distinct from p_employee);
 if p_start is null or p_end is null or p_end<=p_start or p_end>now() or p_end-p_start>interval '48 hours' then raise exception 'Invalid historical interval';end if;
 if length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Reason required';end if;
 perform pg_advisory_xact_lock(901736,1);
 if p_correction is not null then
 select * into old_request from wf_secure.time_entry_requests where id=p_correction and agency_id=p_agency and employee_id=p_employee and status='approved' for update;
 if not found then raise exception 'Correction target unavailable';end if;
 end if;
 if exists(select 1 from wf_secure.time_entry_requests x where x.agency_id=p_agency and x.employee_id=p_employee and x.status in ('pending','approved') and x.id is distinct from p_correction and x.begins_at<p_end and x.ends_at>p_start) then raise exception 'Overlapping time entry';end if;
 if exists(select 1 from wf_secure.work_hour_entries w where w.agency_id=p_agency and w.employee_id=p_employee and w.state='worked' and w.superseded_at is null and w.id is distinct from old_request.ledger_id and w.begins_at<p_end and w.ends_at>p_start) then raise exception 'Overlapping worked record';end if;
 insert into wf_secure.time_entry_requests(agency_id,employee_id,submitted_by,category,begins_at,ends_at,reason,correction_of) values(p_agency,p_employee,auth.uid(),p_category,p_start,p_end,trim(p_reason),p_correction) returning id into rid;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,auth.uid(),'time_entry',rid,'submitted',jsonb_build_object('correction_of',p_correction));
 return rid;
end $$;
create function public.wf_time_entry_decide(p_request uuid,p_approve boolean,p_reason text) returns text
language plpgsql security definer set search_path='' as $$
declare r wf_secure.time_entry_requests; old_request wf_secure.time_entry_requests; lid uuid; decision text;
begin
 perform wf_secure.wf_require_aal2();
 perform pg_advisory_xact_lock(901736,1);
 select * into r from wf_secure.time_entry_requests where id=p_request and status='pending' for update;
 if not found then raise exception 'Request unavailable' using errcode='42501';end if;
 perform wf_secure.work_hour_scope(r.agency_id,r.employee_id,true);
 if auth.uid()=r.submitted_by then raise exception 'Independent reviewer required' using errcode='42501';end if;
 if p_approve is null or length(trim(coalesce(p_reason,''))) not between 4 and 500 then raise exception 'Decision and reason required';end if;
 if p_approve then
 if r.correction_of is not null then
 select * into old_request from wf_secure.time_entry_requests where id=r.correction_of and agency_id=r.agency_id and employee_id=r.employee_id and status='approved' for update;
 if not found then raise exception 'Correction target changed';end if;
 end if;
 if exists(select 1 from wf_secure.work_hour_entries w where w.agency_id=r.agency_id and w.employee_id=r.employee_id and w.state='worked' and w.superseded_at is null and w.id is distinct from old_request.ledger_id and w.begins_at<r.ends_at and w.ends_at>r.begins_at) then raise exception 'Overlapping worked record';end if;
 if old_request.id is not null then
 update wf_secure.work_hour_entries set superseded_at=now() where id=old_request.ledger_id and superseded_at is null;
 if not found then raise exception 'Original ledger record changed';end if;
 update wf_secure.time_entry_requests set status='superseded' where id=old_request.id;
 end if;
 insert into wf_secure.work_hour_entries(agency_id,employee_id,category,begins_at,ends_at,state,entered_by) values(r.agency_id,r.employee_id,r.category,r.begins_at,r.ends_at,'worked',auth.uid()) returning id into lid;
 decision:='approved';
 else decision:='denied';end if;
 update wf_secure.time_entry_requests set status=decision,ledger_id=lid,reviewed_by=auth.uid(),reviewed_at=now(),review_reason=trim(p_reason) where id=r.id;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(r.agency_id,auth.uid(),'time_entry',r.id,decision,jsonb_build_object('ledger_id',lid,'correction_of',r.correction_of,'reason',trim(p_reason)));
 return decision;
end $$;
create function public.wf_time_entry_board(p_agency uuid,p_start timestamptz,p_end timestamptz) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare report jsonb;
begin
 report:=public.wf_work_hours_report(p_agency,p_start,p_end);
 return jsonb_build_object('activation_locked',true,'actor',auth.uid(),'mine',coalesce((select jsonb_agg(to_jsonb(r) - 'agency_id' order by r.begins_at desc) from wf_secure.time_entry_requests r where r.agency_id=p_agency and r.employee_id=auth.uid() and r.begins_at<p_end and r.ends_at>p_start),'[]'::jsonb),
 'review',coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'employee_id',r.employee_id,'employee',s.display_label,'category',r.category,'begins_at',r.begins_at,'ends_at',r.ends_at,'reason',r.reason,'status',r.status) order by r.begins_at) from wf_secure.time_entry_requests r join public.staff_access s on s.user_id=r.employee_id and s.enabled where r.agency_id=p_agency and r.status='pending' and r.employee_id<>auth.uid() and r.submitted_by<>auth.uid() and r.begins_at<p_end and r.ends_at>p_start and public.wf_has_permission(p_agency,'coverage.approve',r.employee_id)),'[]'::jsonb));
end $$;
revoke all on function public.wf_time_entry_submit(uuid,uuid,text,timestamptz,timestamptz,text,uuid),public.wf_time_entry_decide(uuid,boolean,text),public.wf_time_entry_board(uuid,timestamptz,timestamptz) from public,anon,authenticated,service_role;
grant execute on function public.wf_time_entry_submit(uuid,uuid,text,timestamptz,timestamptz,text,uuid),public.wf_time_entry_decide(uuid,boolean,text),public.wf_time_entry_board(uuid,timestamptz,timestamptz) to authenticated;
-- Replace the old uniqueness rule with an active-only equivalent so a later
-- correction may restore a previously superseded interval.
do $$ declare n text; begin select conname into n from pg_constraint where conrelid='wf_secure.work_hour_entries'::regclass and contype='u' and pg_get_constraintdef(oid) like 'UNIQUE (agency_id, employee_id, begins_at, ends_at, category, state)%'; if n is null then raise exception 'Expected ledger uniqueness missing';end if; execute format('alter table wf_secure.work_hour_entries drop constraint %I',n);end $$;
create unique index work_hour_active_exact on wf_secure.work_hour_entries(agency_id,employee_id,begins_at,ends_at,category,state) where superseded_at is null;
