create function public.wf_master_schedule_options(p_agency uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform wf_secure.schedule_command_scope(p_agency);
 return jsonb_build_object('activation_locked',true,'actor',auth.uid(),
 'versions',coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'state',v.state,'start',v.starts_on,'end',v.ends_before,'prior',v.prior_id,'created_at',v.created_at) order by v.created_at desc) from wf_secure.master_schedule_versions v where v.agency_id=p_agency),'[]'::jsonb),
 'employees',coalesce((select jsonb_agg(jsonb_build_object('id',m.user_id,'name',s.display_label,'rank',m.rank,'shift',m.shift_name) order by s.display_label) from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and lower(m.division)='patrol' and m.rank in ('Officer','Corporal','Sergeant','Lieutenant')),'[]'::jsonb),
 'drafts',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'start',d.starts_on,'end',d.ends_before) order by d.created_at desc) from wf_secure.patrol_schedule_drafts d where d.agency_id=p_agency),'[]'::jsonb));
end $$;
create function public.wf_master_schedule_history(p_agency uuid,p_version uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform wf_secure.schedule_command_scope(p_agency);
 if not exists(select 1 from wf_secure.master_schedule_versions where id=p_version and agency_id=p_agency) then raise exception 'Version unavailable' using errcode='42501';end if;
 return jsonb_build_object('activation_locked',true,'version',p_version,'events',coalesce((select jsonb_agg(jsonb_build_object('action',a.action,'at',a.created_at,'changes',a.changes) order by a.id) from public.wf_audit a where a.agency_id=p_agency and a.target_type='master_schedule' and a.target_id=p_version),'[]'::jsonb));
end $$;
revoke all on function public.wf_master_schedule_options(uuid),public.wf_master_schedule_history(uuid,uuid) from public,anon,authenticated,service_role;
grant execute on function public.wf_master_schedule_options(uuid),public.wf_master_schedule_history(uuid,uuid) to authenticated;