CREATE OR REPLACE FUNCTION wf_secure.coverage_work_math(p_start timestamp with time zone, p_end timestamp with time zone, p_work jsonb)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
with work as (
 select x.b,x.e from jsonb_to_recordset(p_work) x(b timestamptz,e timestamptz) where x.e>x.b
), all_work as (
 select b,e from work union all select p_start,p_end
), merged as (
 select unnest(range_agg(tstzrange(b,e,'[)'))) r from all_work
), candidate_window_ends as (
 select p_end as finish
 union select p_start
 union select p_end+interval '336 hours'
 union select upper(r) from merged
 union select lower(r)+interval '336 hours' from merged
), impacted_windows as (
 select w.finish,coalesce(sum(extract(epoch from(least(upper(m.r),w.finish)-greatest(lower(m.r),w.finish-interval '336 hours')))/3600) filter(where m.r && tstzrange(w.finish-interval '336 hours',w.finish,'[)')),0) hours
 from candidate_window_ends w cross join merged m
 where w.finish>p_start and w.finish<p_end+interval '336 hours'
 group by w.finish
), metrics as (
 select coalesce(max(extract(epoch from(upper(r)-lower(r)))/3600) filter(where r && tstzrange(p_start,p_end,'[)')),0) continuous,
 coalesce(sum(extract(epoch from(least(upper(r),p_end)-greatest(lower(r),p_end-interval '336 hours')))/3600) filter(where r && tstzrange(p_end-interval '336 hours',p_end,'[)')),0) period_hours from merged
)
select jsonb_build_object('conflict',exists(select 1 from work where b<p_end and e>p_start),'continuous_hours',continuous,'period_hours',period_hours,'blocked',continuous>18,'max_impacted_period_hours',greatest(period_hours,coalesce((select max(hours) from impacted_windows),0)),'warning',greatest(period_hours,coalesce((select max(hours) from impacted_windows),0))>120) from metrics;
$function$;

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
union all
select v.id,v.created_at,coalesce(c.approved_at,v.created_at),'Shift Assignment','Coverage Volunteer (v2)',v.status::text
from wf_secure.coverage_volunteers v join wf_secure.coverage_opportunities o on o.id=v.opportunity_id left join wf_secure.coverage_confirmed_assignments c on c.volunteer_id=v.id and c.agency_id=o.agency_id and c.employee_id=v.employee_id
where o.agency_id=p_agency and v.employee_id=viewer
union all
select t.id,t.created_at,coalesce(t.reviewed_at,t.created_at),'Shift Assignment','Time Entry — '||replace(t.category,'_',' '),t.status::text
from wf_secure.time_entry_requests t where t.agency_id=p_agency and t.employee_id=viewer
)
select coalesce(jsonb_agg(jsonb_build_object('id',id,'source',source,'kind',kind,'status',status,'created_at',created_at,'updated_at',updated_at) order by updated_at desc),'[]'::jsonb) into result from requests;
return result;
end $function$;