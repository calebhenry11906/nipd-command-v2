-- Pure calculation assertions, no data writes.
DO $test$
DECLARE b timestamptz:='2027-01-01 12:00+00'; w jsonb; r jsonb;
BEGIN
 SELECT jsonb_agg(jsonb_build_object('b',b+i*interval '24 hours','e',b+i*interval '24 hours'+interval '12 hours')) INTO w FROM generate_series(1,9) i;
 r:=wf_secure.coverage_work_math(b,b+interval '12 hours',w);
 IF (r->>'max_impacted_period_hours')::numeric IS DISTINCT FROM 120 OR (r->>'warning')::boolean IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL exact 120 future window'; END IF;
 r:=wf_secure.coverage_work_math(b,b+interval '12 hours',w||jsonb_build_array(jsonb_build_object('b',b+interval '10 days','e',b+interval '10 days 1 minute')));
 IF (r->>'period_hours')::numeric IS DISTINCT FROM 12 OR (r->>'warning')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL later impacted window';END IF;
 r:=wf_secure.coverage_work_math(b,b+interval '12 hours',w||jsonb_build_array(jsonb_build_object('b',b+interval '20 days','e',b+interval '20 days 12 hours')));
 IF (r->>'warning')::boolean IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL unrelated work outside window';END IF;
 r:=wf_secure.coverage_work_math(b,b+interval '12 hours',w||w);
 IF (r->>'max_impacted_period_hours')::numeric IS DISTINCT FROM 120 THEN RAISE EXCEPTION 'FAIL duplicate intervals';END IF;
END $test$;