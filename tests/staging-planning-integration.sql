-- Workforce staging only: fictional records and simulated claims, rolled back even on success.
do $test$
declare a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); h uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); cs uuid:=gen_random_uuid(); hs uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); d uuid; v uuid; abs_id uuid; passed int:=0;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic planning test',true),(a2,'Synthetic separate agency',true);
 insert into auth.users(id,email) values(c,c::text||'@example.invalid'),(h,h::text||'@example.invalid'),(o,o::text||'@example.invalid');
 insert into auth.sessions(id,user_id) values(cs,c),(hs,h),(os,o);
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(c,'Synthetic captain','Patrol','Captain',true),(h,'Synthetic chief','Patrol','Chief',true),(o,'Synthetic officer','Patrol','Officer',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,c,'Captain','Patrol','Alpha',true),(a,h,'Chief','Patrol','Alpha',true),(a,o,'Officer','Patrol','Alpha',true),(a2,o,'Officer','Patrol','Alpha',true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 begin perform public.wf_schedule_create_draft(a,'2027-01-04','2027-01-04','2027-01-18',true,true,true);raise exception using errcode='ZX002',message='FAIL officer command access';exception when sqlstate '42501' then passed:=passed+1;end;
 if public.wf_my_requests_summary(a) is distinct from '[]'::jsonb then raise exception 'FAIL empty requests';end if;passed:=passed+1;
 if public.wf_policy_library(a) is distinct from '[]'::jsonb then raise exception 'FAIL empty policy library';end if;passed:=passed+1;
 update public.wf_agencies set active=false where id=a;
 begin perform public.wf_my_requests_summary(a);raise exception using errcode='ZX002',message='FAIL inactive agency request reads';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform public.wf_directory_list(a);raise exception using errcode='ZX002',message='FAIL inactive agency directory reads';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform public.wf_policy_library(a);raise exception using errcode='ZX002',message='FAIL inactive agency policy reads';exception when sqlstate '42501' then passed:=passed+1;end;
 update public.wf_agencies set active=true where id=a;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',cs,'role','authenticated')::text,true);
 begin perform public.wf_schedule_create_draft(a,'2027-01-05','2027-01-04','2027-01-18',true,true,true);raise exception using errcode='ZX002',message='FAIL invalid anchor';exception when sqlstate 'P0001' then passed:=passed+1;end;
 d:=public.wf_schedule_create_draft(a,'2027-01-04','2027-01-04','2027-01-18',true,true,true);
 if d is null then raise exception 'FAIL create draft';end if;passed:=passed+1;
 begin perform public.wf_schedule_set_on_call(a,d,'2027-01-04',o);raise exception using errcode='ZX002',message='FAIL prior overnight conflict';exception when sqlstate 'P0001' then passed:=passed+1;end;
 perform public.wf_schedule_set_on_call(a,d,'2027-01-05',o);
 perform public.wf_schedule_set_on_call(a,d,'2027-01-05',o);
 if (select count(*) from wf_secure.patrol_draft_on_call where draft_id=d and work_date='2027-01-05')<>1 then raise exception 'FAIL duplicate on-call';end if;passed:=passed+1;
 begin perform public.wf_schedule_set_on_call(a,d,'2027-01-06',o);raise exception using errcode='ZX002',message='FAIL on-call scheduled work conflict';exception when sqlstate 'P0001' then passed:=passed+1;end;
 v:=public.wf_master_schedule_create(a,d,null,'Fictional test only');
 if public.wf_master_schedule_transition(a,v,'submit','Fictional submit') is distinct from 'submitted' then raise exception 'FAIL submit';end if;passed:=passed+1;
 begin perform public.wf_master_schedule_transition(a,v,'approve','Fictional self approve');raise exception using errcode='ZX002',message='FAIL creator approval';exception when sqlstate '42501' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',h,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',hs,'role','authenticated')::text,true);
 if public.wf_master_schedule_transition(a,v,'approve','Fictional independent approval') is distinct from 'approved' then raise exception 'FAIL approve';end if;passed:=passed+1;
 if not exists(select 1 from wf_secure.master_schedule_versions where id=v and approved_snapshot is not null and reviewed_by=h) then raise exception 'FAIL approved snapshot';end if;passed:=passed+1;
 insert into public.wf_absences(agency_id,user_id,kind,begins_at,ends_at,approved) values(a,o,'vacation','2027-01-06 12:00+00','2027-01-06 18:00+00',true) returning id into abs_id;
 begin perform public.wf_master_schedule_transition(a,v,'publish','Fictional changed snapshot');raise exception using errcode='ZX002',message='FAIL changed snapshot publication';exception when sqlstate 'P0001' then passed:=passed+1;end;
 if exists(select 1 from wf_secure.master_schedule_publications where version_id=v) then raise exception 'FAIL publication persisted';end if;passed:=passed+1;
 begin perform wf_secure.coverage_require_certified(a);raise exception using errcode='ZX002',message='FAIL coverage remains locked';exception when sqlstate '42501' then passed:=passed+1;end;
 if passed<>18 then raise exception 'FAIL assertion count %',passed;end if;
 raise exception using errcode='ZX001',message='Rollback fictional planning records';
 exception when sqlstate 'ZX001' then null;end;
 perform set_config('request.jwt.claims','{}',true);
end $test$;