create function public.wf_schedule_draft_options(p_agency uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform wf_secure.schedule_command_scope(p_agency);
 return jsonb_build_object('activation_locked',true,'drafts',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'start',d.starts_on,'end',d.ends_before,'anchor',d.anchor) order by d.created_at desc) from wf_secure.patrol_schedule_drafts d where d.agency_id=p_agency),'[]'::jsonb),'employees',coalesce((select jsonb_agg(jsonb_build_object('id',m.user_id,'name',s.display_label,'shift',m.shift_name) order by s.display_label) from public.wf_members m join public.staff_access s on s.user_id=m.user_id and s.enabled where m.agency_id=p_agency and m.enabled and lower(m.division)='patrol' and lower(m.shift_name) in ('alpha','bravo','charlie','delta')),'[]'::jsonb));
end $$;
revoke all on function public.wf_schedule_draft_options(uuid) from public,anon,authenticated,service_role;
grant execute on function public.wf_schedule_draft_options(uuid) to authenticated;
