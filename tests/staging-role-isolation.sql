-- Synthetic database authorization regression; no real users or persistent fixtures.
-- This is NOT a real Auth sign-in or signed JWT test.
do $test$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); u uuid; s uuid; r text; result jsonb; passed int:=0; claims jsonb;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic security fixture A',true),(b,'Synthetic security fixture B',true);
 foreach r in array array['Officer','Corporal','Sergeant','Lieutenant','Captain','Chief','Civilian'] loop
 u:=gen_random_uuid();s:=gen_random_uuid();
 insert into auth.users(id,email) values(u,u::text||'@example.invalid');
 insert into auth.sessions(id,user_id) values(s,u);
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(u,'Synthetic '||r,'Patrol',r,true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,u,r,'Patrol','Alpha',true);
 claims:=jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s,'role','authenticated');
 perform set_config('request.jwt.claims',claims::text,true);
 perform wf_secure.wf_require_aal2();passed:=passed+1;
 result:=public.wf_work_hours_report(a,((now() at time zone 'America/Chicago')::date::timestamp at time zone 'America/Chicago'),(((now() at time zone 'America/Chicago')::date+14)::timestamp at time zone 'America/Chicago'));
 if not exists(select 1 from jsonb_array_elements(result->'employees') e where e->>'employee_id'=u::text) then raise exception 'FAIL own report %',r;end if;passed:=passed+1;
 begin perform public.wf_work_hours_report(b,((now() at time zone 'America/Chicago')::date::timestamp at time zone 'America/Chicago'),(((now() at time zone 'America/Chicago')::date+14)::timestamp at time zone 'America/Chicago'));raise exception 'FAIL cross agency %',r;exception when insufficient_privilege then passed:=passed+1;end;
 if r in ('Captain','Chief') then perform public.wf_master_schedule_options(a);passed:=passed+1;
 else begin perform public.wf_master_schedule_options(a);raise exception 'FAIL command access %',r;exception when insufficient_privilege then passed:=passed+1;end;end if;
 begin perform public.wf_master_schedule_options(b);raise exception 'FAIL external command %',r;exception when insufficient_privilege then passed:=passed+1;end;
 begin perform public.wf_time_entry_decide(gen_random_uuid(),true,'Synthetic denial');raise exception 'FAIL invalid approval %',r;exception when insufficient_privilege then passed:=passed+1;end;
 update public.staff_access set enabled=false where user_id=u;
 begin perform wf_secure.wf_require_aal2();raise exception 'FAIL suspended %',r;exception when insufficient_privilege then passed:=passed+1;end;
 update public.staff_access set enabled=true where user_id=u;
 delete from auth.sessions where id=s and user_id=u;
 begin perform wf_secure.wf_require_aal2();raise exception 'FAIL revoked %',r;exception when insufficient_privilege then passed:=passed+1;end;
 end loop;
 if passed<>56 then raise exception 'FAIL assertion count %',passed;end if;
 raise exception using errcode='ZX001',message='Rollback synthetic fixtures';
 exception when sqlstate 'ZX001' then null;end;
 perform set_config('request.jwt.claims','{}',true);
end $test$;
