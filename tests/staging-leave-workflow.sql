-- Staging only; simulated claims, isolated fixtures, automatic rollback.
do $test$
declare a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); sg uuid:=gen_random_uuid(); lt uuid:=gen_random_uuid(); us uuid:=gen_random_uuid(); gs uuid:=gen_random_uuid(); ls uuid:=gen_random_uuid(); r uuid; r2 uuid; r3 uuid; b timestamptz:=now()+interval '10 days'; e timestamptz:=now()+interval '11 days'; passed int:=0;
begin
 begin
 insert into public.wf_agencies(id,name,active) values(a,'Synthetic leave test',true);
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(sg,sg::text||'@example.invalid'),(lt,lt::text||'@example.invalid');
 insert into auth.sessions(id,user_id) values(us,u),(gs,sg),(ls,lt);
 insert into public.staff_access(user_id,display_label,division,rank,enabled) values(u,'Synthetic officer','Patrol','Officer',true),(sg,'Synthetic sergeant','Patrol','Sergeant',true),(lt,'Synthetic lieutenant','Patrol','Lieutenant',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a,lt,'Lieutenant','Patrol','Alpha',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled,supervisor_id) values(a,sg,'Sergeant','Patrol','Alpha',true,lt),(a,u,'Officer','Patrol','Alpha',true,sg);
 insert into public.wf_agencies(id,name,active) values(a2,'Synthetic second agency',true);
 insert into public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) values(a2,sg,'Sergeant','Patrol','Alpha',true),(a2,u,'Officer','Patrol','Alpha',true);
 insert into public.wf_leave_authorities(agency_id,user_id,enabled) values(a,lt,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',us,'role','authenticated')::text,true);
 r:=public.wf_request_leave(a,'vacation',b,e);
 if not exists(select 1 from public.wf_leave_requests where id=r and status='supervisor' and reviewer_id=sg) then raise exception 'FAIL submission';end if;passed:=passed+1;
 begin perform public.wf_request_leave(a,'training',b,e);raise exception using errcode='ZX002',message='FAIL overlap';exception when sqlstate 'P0001' or insufficient_privilege then passed:=passed+1;end;
 begin perform public.wf_decide_leave(r,true,null);raise exception using errcode='ZX002',message='FAIL self approval';exception when sqlstate 'P0001' or insufficient_privilege then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',lt,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ls,'role','authenticated')::text,true);
 begin perform public.wf_decide_leave(r,true,null);raise exception using errcode='ZX002',message='FAIL wrong first-level rank';exception when sqlstate 'P0001' or insufficient_privilege then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',sg,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',gs,'role','authenticated')::text,true);
 begin perform public.wf_decide_leave(r,null,null);raise exception using errcode='ZX002',message='FAIL null leave decision';exception when sqlstate '22004' then passed:=passed+1;end;
 begin perform public.wf_decide_shift(gen_random_uuid(),null,null);raise exception using errcode='ZX002',message='FAIL null shift decision';exception when sqlstate '22004' then passed:=passed+1;end;
 update public.wf_agencies set active=false where id=a;
 begin perform public.wf_decide_leave(r,true,null);raise exception using errcode='ZX002',message='FAIL inactive agency approval';exception when sqlstate 'P0001' then passed:=passed+1;end;
 update public.wf_agencies set active=true where id=a;
 if public.wf_decide_leave(r,true,null) is distinct from 'final' then raise exception 'FAIL first approval';end if;passed:=passed+1;
 begin perform public.wf_decide_leave(r,true,null);raise exception using errcode='ZX002',message='FAIL repeated approval';exception when sqlstate 'P0001' or insufficient_privilege then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',lt,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ls,'role','authenticated')::text,true);
 if public.wf_decide_leave(r,true,null) is distinct from 'approved' then raise exception 'FAIL final approval';end if;passed:=passed+1;
 if not exists(select 1 from public.wf_leave_requests l join public.wf_absences x on x.id=l.absence_id where l.id=r and x.approved and x.user_id=u and x.begins_at=b and x.ends_at=e) then raise exception 'FAIL absence';end if;passed:=passed+1;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',us,'role','authenticated')::text,true);
 r2:=public.wf_request_leave(a,'training',b+interval '2 days',e+interval '2 days');
 r3:=public.wf_request_leave(a,'vacation',b+interval '4 days',e+interval '4 days');
 update public.wf_agencies set active=false where id=a;
 begin perform public.wf_cancel_leave(r3);raise exception using errcode='ZX002',message='FAIL inactive agency cancellation';exception when sqlstate 'P0001' then passed:=passed+1;end;
 update public.wf_agencies set active=true where id=a;
 perform public.wf_cancel_leave(r3);
 if not exists(select 1 from public.wf_leave_requests where id=r3 and status='cancelled') then raise exception 'FAIL cancel';end if;passed:=passed+1;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',sg,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',gs,'role','authenticated')::text,true);
 if public.wf_decide_leave(r2,false,'Fictional denial') is distinct from 'denied' then raise exception 'FAIL denial';end if;passed:=passed+1;
 if not exists(select 1 from public.wf_audit where agency_id=a and target_id=r and action='approved' and actor_id=lt) then raise exception 'FAIL audit';end if;passed:=passed+1;
 if not exists(select 1 from public.wf_notification_outbox where agency_id=a and event_key='leave-decision:'||r::text||':approved' and recipient_id=u) then raise exception 'FAIL outbox';end if;passed:=passed+1;
 if passed<>16 then raise exception 'FAIL count %',passed;end if;
 raise exception using errcode='ZX001',message='Rollback fictional records';
 exception when sqlstate 'ZX001' then null;end;
 perform set_config('request.jwt.claims','{}',true);
end $test$;