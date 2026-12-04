-- Pure calculation tests; no database records modified.
do $test$
declare b timestamptz:='2026-01-05 12:00+00'; e timestamptz:=b+interval '12 hours'; a jsonb; z jsonb; r jsonb; w jsonb; n int;
begin
 select jsonb_agg(jsonb_build_object('employee',id,'rank',rank,'begins',b,'ends',e)) into a from (values(gen_random_uuid(),'Lieutenant'),(gen_random_uuid(),'Sergeant'),(gen_random_uuid(),'Officer'),(gen_random_uuid(),'Officer'),(gen_random_uuid(),'Officer')) v(id,rank);
 r:=wf_secure.staffing_interval_math(b,e,5,a,'[]');
 if (r->>'minimum_available')::int<>5 or (r->>'qualified_coverage_hours')::numeric<>0 then raise exception 'FAIL full staffing';end if;
 r:=wf_secure.staffing_interval_math(b,e,5,a||a,'[]');
 if (r->>'minimum_available')::int<>5 then raise exception 'FAIL duplicate';end if;
 z:=jsonb_build_array(jsonb_build_object('employee',a->0->>'employee','begins',b,'ends',b+interval '6 hours'));
 r:=wf_secure.staffing_interval_math(b,e,5,a,z);
 if (r->>'coverage_hours')::numeric<>6 or (r->>'lieutenant_hours')::numeric<>6 then raise exception 'FAIL partial absence';end if;
 r:=wf_secure.staffing_interval_math(b,e,5,'[]','[]');
 if (r->>'coverage_hours')::numeric<>60 or (r->>'qualified_coverage_hours')::numeric<>60 then raise exception 'FAIL empty shift';end if;
 select count(*) into n from wf_secure.rotation_days('2026-01-05','2026-01-05','2026-01-19',true,true,true) where shift_name='Alpha';
 if n<>7 then raise exception 'FAIL rotation count';end if;
 if exists(select work_date from wf_secure.rotation_days('2026-01-05','2026-01-05','2026-01-19',true,true,true) group by work_date having count(*)<>2) then raise exception 'FAIL rotation pairing';end if;
 if not exists(select 1 from wf_secure.rotation_days('2026-01-05','2026-03-02','2026-03-16',true,true,true) where shift_name='Alpha' and (begins_at at time zone 'America/Chicago')::time='17:45') then raise exception 'FAIL eight week flip';end if;
 w:=jsonb_build_array(jsonb_build_object('b',b,'e',b+interval '12 hours','category','patrol','state','worked'),jsonb_build_object('b',b+interval '12 hours','e',b+interval '18 hours','category','training','state','planned'));
 r:=wf_secure.work_hour_metrics(b,b+interval '336 hours',w);
 if (r->>'projected_hours')::numeric<>18 or (r->>'worked_hours')::numeric<>12 or (r->>'blocked')::boolean then raise exception 'FAIL 18 hour threshold';end if;
 r:=wf_secure.coverage_work_math(b+interval '12 hours',b+interval '18 hours 1 minute',jsonb_build_array(jsonb_build_object('b',b,'e',b+interval '12 hours')));
 if not (r->>'blocked')::boolean or (r->>'conflict')::boolean then raise exception 'FAIL continuous over limit';end if;
 select jsonb_agg(jsonb_build_object('b',b+i*interval '24 hours','e',b+i*interval '24 hours'+interval '12 hours','category','patrol','state','planned')) into w from generate_series(0,9) i;
 r:=wf_secure.work_hour_metrics(b,b+interval '336 hours',w);
 if (r->>'projected_hours')::numeric<>120 or (r->>'warning')::boolean then raise exception 'FAIL exact 120';end if;
 r:=wf_secure.work_hour_metrics(b,b+interval '336 hours',w||jsonb_build_array(jsonb_build_object('b',b+interval '10 days','e',b+interval '10 days 1 minute','category','activated_on_call','state','worked')));
 if not (r->>'warning')::boolean or (r->>'worked_hours')::numeric<=0 then raise exception 'FAIL over 120';end if;
end $test$;