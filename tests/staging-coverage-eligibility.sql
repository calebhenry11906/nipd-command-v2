-- Rollback-only coverage eligibility tests; never enable or call operational finalization.
do $test$
declare a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); sg uuid:=gen_random_uuid(); lt uuid:=gen_random_uuid(); sh uuid; opp uuid; vol uuid; b timestamptz:=now()+interval '30 days'; e timestamptz:=b+interval '12 hours'; r jsonb; passed int:=0;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic coverage eligibility',true);
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(sg,sg::text||'@example.invalid'),(lt,lt::text||'@example.invalid');
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(u,'Fictional officer','Patrol','Officer',true),(sg,'Fictional sergeant','Patrol','Sergeant',true),(lt,'Fictional lieutenant','Patrol','Lieutenant',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,lt,'Lieutenant','Patrol','Bravo',true),(a,sg,'Sergeant','Patrol','Alpha',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled,supervisor_id) values(a,u,'Officer','Patrol','Alpha',true,sg);
 insert into public.wf_shifts(agency_id,shift_name,begins_at,ends_at) values(a,'Bravo',b,e) returning id into sh;
 insert into wf_secure.coverage_opportunities(agency_id,shift_id,begins_at,ends_at,required_role,positions,created_by) values(a,sh,b,e,'patrol',1,lt) returning id into opp;
 insert into wf_secure.coverage_volunteers(opportunity_id,employee_id,releasing_supervisor,receiving_supervisor) values(opp,u,sg,lt) returning id into vol;
 r:=wf_secure.coverage_validate_assignment(vol);
 if (r->>'conflict')::boolean is distinct from false or (r->>'blocked')::boolean is distinct from false then raise exception 'FAIL valid eligibility';end if;passed:=passed+1;
 update wf_secure.coverage_opportunities set required_role='Lieutenant' where id=opp;
 begin perform wf_secure.coverage_validate_assignment(vol);raise exception using errcode='ZX002',message='FAIL qualification';exception when sqlstate 'P0001' then passed:=passed+1;end;
 update wf_secure.coverage_opportunities set required_role='patrol' where id=opp;
 update public.staff_access set enabled=false where user_id=u;
 begin perform wf_secure.coverage_validate_assignment(vol);raise exception using errcode='ZX002',message='FAIL disabled account';exception when sqlstate 'P0001' then passed:=passed+1;end;
 update public.staff_access set enabled=true where user_id=u;
 insert into public.wf_absences(agency_id,user_id,kind,begins_at,ends_at,approved) values(a,u,'vacation',b,e,true);
 begin perform wf_secure.coverage_validate_assignment(vol);raise exception using errcode='ZX002',message='FAIL leave conflict';exception when sqlstate 'P0001' then passed:=passed+1;end;
 delete from public.wf_absences where agency_id=a and user_id=u;
 insert into public.wf_details(agency_id,safe_description,begins_at,ends_at,assigned_user) values(a,'Fictional detail',b,b+interval '1 hour',u);
 begin perform wf_secure.coverage_validate_assignment(vol);raise exception using errcode='ZX002',message='FAIL detail conflict';exception when sqlstate 'P0001' then passed:=passed+1;end;
 delete from public.wf_details where agency_id=a;
 insert into wf_secure.work_hour_entries(agency_id,employee_id,category,begins_at,ends_at,state,entered_by) values(a,u,'training',b-interval '6 hours',b,'planned',sg);
 r:=wf_secure.coverage_validate_assignment(vol);
 if (r->>'blocked')::boolean is distinct from false then raise exception 'FAIL exact 18';end if;passed:=passed+1;
 update wf_secure.work_hour_entries set begins_at=b-interval '6 hours 1 minute' where agency_id=a;
 begin perform wf_secure.coverage_validate_assignment(vol);raise exception using errcode='ZX002',message='FAIL above 18';exception when sqlstate 'P0001' then passed:=passed+1;end;
 begin perform wf_secure.coverage_require_certified(a);raise exception using errcode='ZX002',message='FAIL certification lock';exception when insufficient_privilege then passed:=passed+1;end;
 if exists(select 1 from wf_secure.coverage_confirmed_assignments where agency_id=a) then raise exception 'FAIL unexpected confirmed assignment';end if;passed:=passed+1;
 if passed<>9 then raise exception 'FAIL assertion count %',passed;end if;
 raise exception using errcode='ZX001',message='Rollback fictional coverage fixtures';
 exception when sqlstate 'ZX001' then null;end;
end $test$;