-- Preserve existing grants and role permissions; fail closed on inactive target agencies and missing explicit actions.
CREATE OR REPLACE FUNCTION public.wf_admin_access_overview(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare caller uuid:=auth.uid();
declare is_admin boolean;
declare output jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
 if caller is null then raise exception 'Unauthenticated' using errcode='42501'; end if;
 select exists(
 select 1 from public.wf_site_administrators sa
 join public.wf_members m on m.user_id=sa.user_id and m.agency_id=sa.agency_id and m.enabled
 join public.staff_access x on x.user_id=sa.user_id and x.enabled
 join public.wf_agencies ag on ag.id=sa.agency_id and ag.active
 where sa.agency_id=p_agency and sa.user_id=caller and sa.enabled
 ) into is_admin;
 if not is_admin then return jsonb_build_object('is_admin',false,'administrators','[]'::jsonb,'delegations','[]'::jsonb,'eligible_accounts','[]'::jsonb); end if;
 select jsonb_build_object(
 'is_admin',true,
 'administrators',(select coalesce(jsonb_agg(jsonb_build_object('user_id',s.user_id,'enabled',s.enabled,'label',coalesce(a.display_label,'Account')) order by s.appointed_at),'[]'::jsonb) from public.wf_site_administrators s left join public.staff_access a on a.user_id=s.user_id where s.agency_id=p_agency),
 'eligible_accounts',(select coalesce(jsonb_agg(jsonb_build_object('user_id',m.user_id,'label',coalesce(a.display_label,'Account'),'rank',m.rank) order by a.display_label),'[]'::jsonb) from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled where m.agency_id=p_agency and m.enabled),
 'delegations',(select coalesce(jsonb_agg(jsonb_build_object('user_id',g.user_id,'person_id',g.target_person_id,'person_name',p.full_name,'enabled',g.enabled,'valid_until',g.valid_until) order by p.full_name),'[]'::jsonb) from public.wf_personnel_edit_delegations g join public.wf_personnel_directory p on p.id=g.target_person_id and p.agency_id=g.agency_id where g.agency_id=p_agency),
 'targets',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.full_name,'rcn',p.rcn) order by p.full_name),'[]'::jsonb) from public.wf_personnel_directory p where p.agency_id=p_agency and p.active)
 ) into output;
 return output;
end $function$;

CREATE OR REPLACE FUNCTION public.wf_admin_set_personnel_edit(p_agency uuid, p_subject uuid, p_person uuid, p_enable boolean, p_reason text, p_expiration timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
begin
 PERFORM wf_secure.wf_require_aal2();
 if p_enable is null then raise exception 'Explicit grant or revoke decision required' using errcode='22004';end if;
 if not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) then raise exception 'Active agency required' using errcode='42501';end if;
 if actor is null or actor=p_subject or p_subject is null then raise exception 'Self delegation denied' using errcode='42501';end if;
 if not exists(select 1 from public.wf_site_administrators s join public.wf_members m on m.user_id=s.user_id and m.agency_id=s.agency_id and m.enabled join public.staff_access a on a.user_id=s.user_id and a.enabled where s.agency_id=p_agency and s.user_id=actor and s.enabled) then raise exception 'Website administrator required' using errcode='42501';end if;
 if not exists(select 1 from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled where m.agency_id=p_agency and m.user_id=p_subject and m.enabled) then raise exception 'Target not an active agency account' using errcode='42501';end if;
 if not exists(select 1 from public.wf_personnel_directory p where p.agency_id=p_agency and p.id=p_person and p.active) then raise exception 'Target employee does not belong to agency' using errcode='42501';end if;
 if length(trim(coalesce(p_reason,'')))<5 then raise exception 'Reason required';end if;
 if p_enable and p_expiration is not null and p_expiration<=now() then raise exception 'Expiration must be in future';end if;
 if p_enable then
 insert into public.wf_personnel_edit_delegations(agency_id,user_id,target_person_id,enabled,valid_until,granted_by,grant_reason)
 values(p_agency,p_subject,p_person,true,p_expiration,actor,left(p_reason,400))
 on conflict(agency_id,user_id,target_person_id) do update set enabled=true,valid_until=excluded.valid_until,granted_by=excluded.granted_by,grant_reason=excluded.grant_reason,updated_at=now();
 else
 update public.wf_personnel_edit_delegations set enabled=false,granted_by=actor,grant_reason=left(p_reason,400),updated_at=now() where agency_id=p_agency and user_id=p_subject and target_person_id=p_person;
 end if;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes)
 values(p_agency,actor,'personnel_edit_permission',p_person,case when p_enable then 'personnel_edit_granted' else 'personnel_edit_revoked' end,
 jsonb_build_object('subject_user_id',p_subject,'reason',left(p_reason,400),'expiration',p_expiration));
end $function$;

CREATE OR REPLACE FUNCTION public.wf_admin_set_website_admin(p_agency uuid, p_subject uuid, p_enable boolean, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
begin
 PERFORM wf_secure.wf_require_aal2();
 if p_enable is null then raise exception 'Explicit grant or revoke decision required' using errcode='22004';end if;
 if not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) then raise exception 'Active agency required' using errcode='42501';end if;
 if actor is null or actor=p_subject or p_subject is null then raise exception 'Self appointment or unauthenticated request denied' using errcode='42501';end if;
 if not exists(select 1 from public.wf_site_administrators s join public.wf_members m on m.user_id=s.user_id and m.agency_id=s.agency_id and m.enabled join public.staff_access a on a.user_id=s.user_id and a.enabled where s.agency_id=p_agency and s.user_id=actor and s.enabled) then raise exception 'Website administrator required' using errcode='42501';end if;
 if not exists(select 1 from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled where m.agency_id=p_agency and m.user_id=p_subject and m.enabled) then raise exception 'Target is not an active agency account' using errcode='42501';end if;
 if length(trim(coalesce(p_reason,'')))<5 then raise exception 'Administrative reason required'; end if;
 if p_enable then
 insert into public.wf_site_administrators(agency_id,user_id,enabled,appointed_by) values(p_agency,p_subject,true,actor)
 on conflict(agency_id,user_id) do update set enabled=true,appointed_by=excluded.appointed_by,appointed_at=now();
 else
 update public.wf_site_administrators set enabled=false where agency_id=p_agency and user_id=p_subject;
 end if;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes)
 values(p_agency,actor,'site_admin',p_subject,case when p_enable then 'site_admin_granted' else 'site_admin_revoked' end,jsonb_build_object('reason',left(p_reason,400)));
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_admin_system_overview(p_agency uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
begin
 PERFORM wf_secure.wf_require_aal2();
 if actor is null or not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) or not exists (
 select 1 from public.wf_site_administrators sa
 join public.wf_members m on m.agency_id=sa.agency_id and m.user_id=sa.user_id and m.enabled
 join public.staff_access s on s.user_id=sa.user_id and s.enabled
 where sa.agency_id=p_agency and sa.user_id=actor and sa.enabled
 ) then raise exception 'Administrator authorization required' using errcode='42501';end if;
 return jsonb_build_object(
 'active_accounts',(select count(*) from public.wf_members where agency_id=p_agency and enabled),
 'website_admins',(select count(*) from public.wf_site_administrators where agency_id=p_agency and enabled),
 'active_edit_delegations',(select count(*) from public.wf_personnel_edit_delegations where agency_id=p_agency and enabled),
 'policy_files',(select count(*) from public.wf_policy_versions v join public.wf_policy_documents p on p.id=v.policy_id where p.agency_id=p_agency and v.document_storage_path is not null),
 'recent_audit',(select coalesce(jsonb_agg(jsonb_build_object('action',r.action,'created_at',r.created_at) order by r.created_at desc),'[]'::jsonb)
 from (select action,created_at from public.wf_audit where agency_id=p_agency order by created_at desc limit 12) r)
 );
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_dispatch_contact_read(p_agency uuid, p_person uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare viewer uuid:=auth.uid();
declare target public.wf_personnel_directory%rowtype;
declare contact public.wf_personnel_private%rowtype;
begin
 PERFORM wf_secure.wf_require_aal2();
 if viewer is null or p_agency is null or p_person is null then
  raise exception 'Authenticated contact lookup required' using errcode='42501';
 end if;
 if not wf_secure.wf_dispatch_contact_eligible(p_agency) then
  raise exception 'Authorized Communications access required' using errcode='42501';
 end if;
 if p_reason is null or p_reason not in ('operational_callout','employee_welfare','emergency_notification') then
  raise exception 'Select a valid operational reason' using errcode='22023';
 end if;
 select * into target from public.wf_personnel_directory
 where id=p_person and agency_id=p_agency and active and not is_demo;
 if not found then
  raise exception 'Employee unavailable to Communications' using errcode='42501';
 end if;
 select * into contact from public.wf_personnel_private
 where agency_id=p_agency and person_id=p_person;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes)
 values(p_agency,viewer,'personnel_contact',p_person,'dispatch_contact_view',
 jsonb_build_object('reason',p_reason,'source','authorized_communications_lookup'));
 return jsonb_build_object(
  'allowed',true,
  'person_name',target.full_name,
  'directory_phone',target.directory_phone,
  'personal_phone',contact.personal_phone,
  'emergency_name',contact.emergency_name,
  'emergency_relationship',contact.emergency_relationship,
  'emergency_phone',contact.emergency_phone
 );
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_personnel_private_can_edit(p_agency uuid, p_person uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
declare actor_rank text;
declare actor_person uuid;
declare allowed boolean:=false;
begin
 PERFORM wf_secure.wf_require_aal2();
 if actor is null or not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) then return false;end if;
 select m.rank into actor_rank from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled where m.agency_id=p_agency and m.user_id=actor and m.enabled;
 if actor_rank is null or not exists(select 1 from public.wf_personnel_directory where id=p_person and agency_id=p_agency and active) then return false;end if;
 if actor_rank in ('Lieutenant','Captain','Chief') then
 select id into actor_person from public.wf_personnel_directory where agency_id=p_agency and auth_user_id=actor and active;
 if actor_person is not null then
 with recursive supervisors as(
 select id,supervisor_person_id,0 depth from public.wf_personnel_directory where id=p_person and agency_id=p_agency
 union all
 select p.id,p.supervisor_person_id,s.depth+1 from public.wf_personnel_directory p join supervisors s on p.id=s.supervisor_person_id where p.agency_id=p_agency and s.depth<15
 )
 select exists(select 1 from supervisors where id=actor_person and depth>0) into allowed;
 end if;
 end if;
 if not allowed then select exists(select 1 from public.wf_personnel_edit_delegations d where d.agency_id=p_agency and d.user_id=actor and d.target_person_id=p_person and d.enabled and (d.valid_until is null or d.valid_until>now())) into allowed;end if;
 return allowed;
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_personnel_private_edit(p_agency uuid, p_person uuid, p_personal_phone text, p_home_address text, p_emergency_name text, p_emergency_relationship text, p_emergency_phone text, p_emergency_address text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
declare actor_rank text;
declare actor_person uuid;
declare approved boolean:=false;
begin
 PERFORM wf_secure.wf_require_aal2();
 if actor is null or not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) then raise exception 'Authentication and active agency required' using errcode='42501';end if;
 select m.rank into actor_rank from public.wf_members m join public.staff_access a on a.user_id=m.user_id and a.enabled where m.user_id=actor and m.agency_id=p_agency and m.enabled;
 if actor_rank is null then raise exception 'Agency membership required' using errcode='42501';end if;
 if not exists(select 1 from public.wf_personnel_directory where agency_id=p_agency and id=p_person and active) then raise exception 'Employee not found' using errcode='42501';end if;
 if actor_rank in ('Lieutenant','Captain','Chief') then
 select id into actor_person from public.wf_personnel_directory where agency_id=p_agency and auth_user_id=actor and active;
 if actor_person is not null then
 with recursive chain as (
 select id,supervisor_person_id,0 depth from public.wf_personnel_directory where id=p_person and agency_id=p_agency
 union all
 select p.id,p.supervisor_person_id,c.depth+1 from public.wf_personnel_directory p join chain c on p.id=c.supervisor_person_id where p.agency_id=p_agency and c.depth<15
 )
 select exists(select 1 from chain where id=actor_person and depth>0) into approved;
 end if;
 end if;
 if not approved then
 select exists(select 1 from public.wf_personnel_edit_delegations g where g.agency_id=p_agency and g.user_id=actor and g.target_person_id=p_person and g.enabled and (g.valid_until is null or g.valid_until>now())) into approved;
 end if;
 if not approved then insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,actor,'personnel_private',p_person,'restricted_profile_edit_denied','{}'::jsonb); return jsonb_build_object('updated',false,'denied',true);end if;
 insert into public.wf_personnel_private(agency_id,person_id,personal_phone,home_address,emergency_name,emergency_relationship,emergency_phone,emergency_address)
 values(p_agency,p_person,nullif(trim(p_personal_phone),''),nullif(trim(p_home_address),''),nullif(trim(p_emergency_name),''),nullif(trim(p_emergency_relationship),''),nullif(trim(p_emergency_phone),''),nullif(trim(p_emergency_address),''))
 on conflict(person_id) do update set personal_phone=excluded.personal_phone,home_address=excluded.home_address,emergency_name=excluded.emergency_name,emergency_relationship=excluded.emergency_relationship,emergency_phone=excluded.emergency_phone,emergency_address=excluded.emergency_address,updated_at=now();
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) values(p_agency,actor,'personnel_private',p_person,'restricted_profile_updated',jsonb_build_object('fields',jsonb_build_array('personal_phone','home_address','emergency_name','emergency_relationship','emergency_phone','emergency_address')));
 return jsonb_build_object('updated',true);
end $function$;

CREATE OR REPLACE FUNCTION wf_secure.wf_personnel_private_read(p_agency uuid, p_person uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();
declare actor_rank text;
declare actor_person uuid;
declare person_name text;
declare allowed boolean:=false;
declare self_view boolean:=false;
declare response jsonb;
begin
 PERFORM wf_secure.wf_require_aal2();
 if actor is null or not exists(select 1 from public.wf_agencies g where g.id=p_agency and g.active) then return jsonb_build_object('allowed',false);end if;
 select m.rank into actor_rank from public.wf_members m
 join public.staff_access a on a.user_id=m.user_id and a.enabled
 where m.agency_id=p_agency and m.user_id=actor and m.enabled;
 if actor_rank is null then return jsonb_build_object('allowed',false);end if;
 select p.full_name,(p.auth_user_id=actor) into person_name,self_view
 from public.wf_personnel_directory p where p.agency_id=p_agency and p.id=p_person and p.active;
 if person_name is null then return jsonb_build_object('allowed',false);end if;
 select p.id into actor_person from public.wf_personnel_directory p
 where p.agency_id=p_agency and p.auth_user_id=actor and p.active;
 if coalesce(self_view,false) then allowed:=true;end if;
 if not allowed and actor_rank in ('Sergeant','Lieutenant','Captain','Chief') and actor_person is not null then
 with recursive chain as (
 select id,supervisor_person_id,0 as depth from public.wf_personnel_directory where id=p_person and agency_id=p_agency
 union all
 select p.id,p.supervisor_person_id,c.depth+1 from public.wf_personnel_directory p join chain c on p.id=c.supervisor_person_id where c.depth<15 and p.agency_id=p_agency
 )
 select exists(select 1 from chain where id=actor_person and depth>0) into allowed;
 end if;
 if not allowed then
 select exists(
 select 1 from public.wf_personnel_edit_delegations g
 where g.agency_id=p_agency and g.user_id=actor and g.target_person_id=p_person and g.enabled
 and (g.valid_until is null or g.valid_until>now())
 ) into allowed;
 end if;
 insert into public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes)
 values(p_agency,actor,'personnel_private',p_person,
 case when allowed then 'restricted_profile_view' else 'restricted_profile_view_denied' end,
 jsonb_build_object('scope',case when self_view then 'self' else 'authorized' end));
 if not allowed then return jsonb_build_object('allowed',false);end if;
 select jsonb_build_object('allowed',true,'personal_phone',x.personal_phone,'home_address',x.home_address,
 'emergency_name',x.emergency_name,'emergency_relationship',x.emergency_relationship,
 'emergency_phone',x.emergency_phone,'emergency_address',x.emergency_address)
 into response from public.wf_personnel_private x where x.agency_id=p_agency and x.person_id=p_person;
 return coalesce(response,jsonb_build_object('allowed',true,'personal_phone',null,'home_address',null,'emergency_name',null,'emergency_relationship',null,'emergency_phone',null,'emergency_address',null));
end $function$;