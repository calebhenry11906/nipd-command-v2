-- Enforce session guard against synthetic invalid claims; no persistent test data.
do $test$
declare bad jsonb; passed integer:=0;
begin
 for bad in select value from jsonb_array_elements(jsonb_build_array(
 '{}'::jsonb,
 jsonb_build_object('sub',gen_random_uuid(),'aal','aal1','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',gen_random_uuid()),
 jsonb_build_object('sub',gen_random_uuid(),'aal','aal2','exp',0,'session_id',gen_random_uuid()),
 jsonb_build_object('sub',gen_random_uuid(),'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id','invalid'),
 jsonb_build_object('sub',gen_random_uuid(),'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',gen_random_uuid())
 )) loop
 perform set_config('request.jwt.claims',bad::text,true);
 begin perform wf_secure.wf_require_aal2();raise exception 'FAIL: invalid claims accepted';exception when insufficient_privilege then passed:=passed+1;end;
 end loop;
 if passed<>5 then raise exception 'FAIL guard count';end if;
 perform set_config('request.jwt.claims','{}',true);
end $test$;