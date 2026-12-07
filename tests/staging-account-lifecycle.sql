-- Rollback-only account lifecycle review. No Auth Admin calls or execution.
do $test$
declare a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); ad1 uuid:=gen_random_uuid(); ad2 uuid:=gen_random_uuid(); us uuid:=gen_random_uuid(); s1 uuid:=gen_random_uuid(); s2 uuid:=gen_random_uuid(); person uuid:=gen_random_uuid(); ap uuid:=gen_random_uuid(); req uuid; r jsonb; passed int:=0;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic lifecycle review',true),(a2,'Synthetic external lifecycle review',true);
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(ad1,ad1::text||'@example.invalid'),(ad2,ad2::text||'@example.invalid');
 insert into auth.sessions(id,user_id) values(us,u),(s1,ad1),(s2,ad2);
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(u,'Fictional officer','Patrol','Officer',true),(ad1,'Fictional admin A','Patrol','Captain',true),(ad2,'Fictional admin B','Patrol','Chief',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,u,'Officer','Patrol','Alpha',true),(a,ad1,'Captain','Patrol','Alpha',true),(a,ad2,'Chief','Patrol','Alpha',true),(a2,ad2,'Chief','Patrol','Alpha',true);
 insert into public.wf_personnel_directory(id,agency_id,auth_user_id,full_name,rank,division,active,is_demo) values(person,a,u,'Fictional officer','Officer','Patrol',true,false),(ap,a,ad2,'Fictional administrator','Chief','Patrol',true,false);
 insert into public.wf_site_administrators(agency_id,user_id,enabled,appointed_by) values(a,ad1,true,ad2);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',us,'role','authenticated')::text,true);
 begin perform public.wf_admin_account_lifecycle_request(a,person,'suspension','Fictional testing only');raise exception using errcode='ZX002',message='FAIL nonadmin request';exception when sqlstate '42501' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',ad1,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s1,'role','authenticated')::text,true);
 begin perform public.wf_admin_account_lifecycle_request(a,person,'suspension','Fictional testing only');raise exception using errcode='ZX002',message='FAIL requires two administrators';exception when sqlstate '42501' then passed:=passed+1;end;
 insert into public.wf_site_administrators(agency_id,user_id,enabled,appointed_by) values(a,ad2,true,ad1);
 begin perform public.wf_admin_account_lifecycle_request(a,ap,'suspension','Fictional testing only');raise exception using errcode='ZX002',message='FAIL protected administrator target';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform public.wf_admin_account_lifecycle_request(a,person,null,'Fictional testing only');raise exception using errcode='ZX002',message='FAIL missing action';exception when sqlstate '22023' then passed:=passed+1;end;
 req:=public.wf_admin_account_lifecycle_request(a,person,'suspension','Fictional testing only');
 if not exists(select 1 from wf_secure.wf_account_lifecycle_requests where id=req and status='pending_independent_review' and requested_by=ad1) then raise exception 'FAIL pending request';end if;passed:=passed+1;
 begin perform public.wf_admin_account_lifecycle_request(a,person,'suspension','Fictional duplicate request');raise exception using errcode='ZX002',message='FAIL duplicate lifecycle request';exception when sqlstate '23505' then passed:=passed+1;end;
 begin perform public.wf_admin_account_lifecycle_decide(a,req,true,'Fictional self approval');raise exception using errcode='ZX002',message='FAIL self approval';exception when sqlstate '42501' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',ad2,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s2,'role','authenticated')::text,true);
 begin perform public.wf_admin_account_lifecycle_decide(a,req,null,'Fictional null decision');raise exception using errcode='ZX002',message='FAIL null decision';exception when sqlstate '22023' then passed:=passed+1;end;
 begin perform public.wf_admin_account_lifecycle_decide(a2,req,true,'Fictional cross agency');raise exception using errcode='ZX002',message='FAIL cross agency';exception when sqlstate '42501' then passed:=passed+1;end;
 r:=public.wf_admin_account_lifecycle_decide(a,req,true,'Fictional independent review');
 if r->>'decision' is distinct from 'approved_for_manual_execution' or r->>'execution_performed' is distinct from 'false' or r->>'session_revoked' is distinct from 'false' then raise exception 'FAIL approval without execution';end if;passed:=passed+1;
 begin perform public.wf_admin_account_lifecycle_decide(a,req,true,'Fictional replay decision');raise exception using errcode='ZX002',message='FAIL replayed decision';exception when sqlstate '42501' then passed:=passed+1;end;
 r:=public.wf_admin_account_execution_preflight(a,req);
 if r->>'policy_eligible' is distinct from 'true' or r->>'execution_enabled' is distinct from 'false' then raise exception 'FAIL preflight lock';end if;passed:=passed+1;
 if not exists(select 1 from auth.sessions where id=us and user_id=u) or not exists(select 1 from public.staff_access where user_id=u and enabled) then raise exception 'FAIL unexpected access mutation';end if;passed:=passed+1;
 if not exists(select 1 from public.wf_audit where agency_id=a and target_id=req and actor_id=ad2 and action='account_lifecycle_decided') then raise exception 'FAIL independent audit';end if;passed:=passed+1;
 update public.wf_site_administrators set enabled=false where agency_id=a and user_id=ad1;
 r:=public.wf_admin_account_execution_preflight(a,req);
 if r->>'policy_eligible' is distinct from 'false' or r->>'execution_enabled' is distinct from 'false' then raise exception 'FAIL revoked initiating administrator';end if;passed:=passed+1;
 update public.wf_site_administrators set enabled=true where agency_id=a and user_id=ad1;
 update public.wf_site_administrators set enabled=false where agency_id=a and user_id=ad2;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',ad1,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s1,'role','authenticated')::text,true);
 r:=public.wf_admin_account_execution_preflight(a,req);
 if r->>'policy_eligible' is distinct from 'false' then raise exception 'FAIL revoked approving administrator';end if;passed:=passed+1;
 update public.wf_site_administrators set enabled=true where agency_id=a and user_id=ad2;
 update public.wf_agencies set active=false where id=a;
 begin perform public.wf_admin_account_execution_preflight(a,req);raise exception using errcode='ZX002',message='FAIL inactive agency preflight';exception when sqlstate '42501' then passed:=passed+1;end;
 if passed<>17 then raise exception 'FAIL assertion count %',passed;end if;
 raise exception using errcode='ZX001',message='Rollback synthetic lifecycle fixtures';
 exception when sqlstate 'ZX001' then null;end;
 perform set_config('request.jwt.claims','{}',true);
end $test$;