-- Run ONLY in Workforce Staging (project qvnldjidqyuwglksdtlm).
-- Auth users must first be created through supported Auth administration.
-- Transactional, intentionally refuses nonempty or active fixtures.
do $$
declare a uuid; b uuid; rec record; uid uuid; supervisor uuid;
begin
 select id into strict a from public.wf_agencies where name='NIPD Auth Test Agency A' and not active;
 select id into strict b from public.wf_agencies where name='NIPD Auth Test Agency B' and not active;
 if exists(select 1 from public.wf_members where agency_id in(a,b)) then raise exception 'Fixture agency is not empty';end if;
 if (select count(*) from auth.users where email in ('nipd-test-officer@example.invalid','nipd-test-corporal@example.invalid','nipd-test-sergeant@example.invalid','nipd-test-lieutenant@example.invalid','nipd-test-captain@example.invalid','nipd-test-chief@example.invalid','nipd-test-admin@example.invalid','nipd-test-external@example.invalid') and email_confirmed_at is not null and not is_anonymous)=8 then null;else raise exception 'Eight confirmed dedicated Auth accounts required';end if;
 for rec in select * from (values
 ('chief','Chief',null::text,false),('captain','Captain','chief',false),('lieutenant','Lieutenant','captain',false),('sergeant','Sergeant','lieutenant',false),('corporal','Corporal','sergeant',false),('officer','Officer','sergeant',false),('admin','Civilian',null,false),('external','Officer',null,true)
 ) v(slug,rank,boss,external) loop
 select id into strict uid from auth.users where email='nipd-test-'||rec.slug||'@example.invalid';
 if exists(select 1 from public.wf_members where user_id=uid) or exists(select 1 from public.staff_access where user_id=uid) or exists(select 1 from public.wf_role_appointments where user_id=uid) then raise exception 'Account already has workforce access: %',rec.slug;end if;
 supervisor:=null;
 if rec.boss is not null then select id into strict supervisor from auth.users where email='nipd-test-'||rec.boss||'@example.invalid';end if;
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(uid,'FICTIONAL TEST '||rec.slug,'Patrol',rec.rank,true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,supervisor_id,enabled) values(case when rec.external then b else a end,uid,rec.rank,'Patrol','Alpha',supervisor,true);
 if rec.slug='admin' then insert into public.wf_role_appointments(agency_id,user_id,role_name,scope,valid_until) values(a,uid,'System Admin','agency',now()+interval '7 days');end if;
 end loop;
 if (select count(*) from public.wf_members where agency_id=a)<>7 or (select count(*) from public.wf_members where agency_id=b)<>1 then raise exception 'Wrong fixture membership count';end if;
 -- Do not activate here: inspect memberships and enroll MFA before separate activation.
end $$;
