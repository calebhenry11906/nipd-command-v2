-- Workforce Staging only. Create inactive isolated agencies; no Auth users or real memberships changed.
do $$
begin
 if exists(select 1 from public.wf_agencies where name in ('NIPD Auth Test Agency A','NIPD Auth Test Agency B')) then raise exception 'Fixture agency already exists; inspect before proceeding';end if;
 insert into public.wf_agencies(name,active,minimum_staff,max_continuous_hours) values
 ('NIPD Auth Test Agency A',false,5,18),('NIPD Auth Test Agency B',false,5,18);
end $$;
