do $test$
declare a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); sup uuid:=gen_random_uuid(); ss uuid:=gen_random_uuid(); r uuid; c uuid; old_l uuid; new_l uuid; b timestamptz:=now()-interval '2 hours'; e timestamptz:=now()-interval '1 hour'; passed int:=0;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic time correction fixture',true);
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(sup,sup::text||'@example.invalid');
 insert into auth.sessions(id,user_id) values(s,u),(ss,sup);
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(u,'Synthetic officer','Patrol','Officer',true),(sup,'Synthetic sergeant','Patrol','Sergeant',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,sup,'Sergeant','Patrol','Alpha',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled,supervisor_id) values(a,u,'Officer','Patrol','Alpha',true,sup);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s,'role','authenticated')::text,true);
 r:=public.wf_time_entry_submit(a,u,'training',b,e,'Original fictional entry',null);
 if r is null then raise exception 'submission failed';end if;passed:=passed+1;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',sup,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 if public.wf_time_entry_decide(r,true,'Fictional approval')<>'approved' then raise exception 'approval failed';end if;passed:=passed+1;
 select ledger_id into old_l from wf_secure.time_entry_requests where id=r;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',s,'role','authenticated')::text,true);
 c:=public.wf_time_entry_submit(a,u,'training',b,e,'Corrected fictional reason',r);
 if not exists(select 1 from wf_secure.time_entry_requests where id=c and status='pending') then raise exception 'correction failed';end if;passed:=passed+1;
 begin perform public.wf_time_entry_submit(a,u,'training',b,e,'Duplicate fictional correction',r);raise exception using errcode='ZX002',message='duplicate unexpectedly accepted';exception when sqlstate 'P0001' or unique_violation then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',sup,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 if public.wf_time_entry_decide(c,true,'Fictional correction approval')<>'approved' then raise exception 'correction approval failed';end if;passed:=passed+1;
 select ledger_id into new_l from wf_secure.time_entry_requests where id=c;
 if not exists(select 1 from wf_secure.time_entry_requests where id=r and status='superseded') or not exists(select 1 from wf_secure.work_hour_entries where id=old_l and superseded_at is not null) or not exists(select 1 from wf_secure.work_hour_entries where id=new_l and superseded_at is null) then raise exception 'ledger reconciliation failed';end if;passed:=passed+1;
 if passed<>6 then raise exception 'wrong assertion count';end if;
 raise exception using errcode='ZX001',message='Rollback fictional time records';
 exception when sqlstate 'ZX001' then null;end;
 perform set_config('request.jwt.claims','{}',true);
end $test$;