DO $test$
DECLARE n int:=0; state_name text;
BEGIN
 IF wf_secure.equipment_validate_issuance('processing',3,3,false) IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL valid full quantity';END IF;n:=n+1;
 FOREACH state_name IN ARRAY ARRAY['supervisor','commander','maintenance','policy','returned','denied','issued',NULL]::text[] LOOP
 BEGIN PERFORM wf_secure.equipment_validate_issuance(state_name,3,3,false);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL state';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 END LOOP;
 BEGIN PERFORM wf_secure.equipment_validate_issuance('processing',3,4,false);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL excess';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.equipment_validate_issuance('processing',3,0,false);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL zero';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.equipment_validate_issuance('processing',3,3,true);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL duplicate';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.equipment_validate_issuance('processing',3,3,null);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL unknown issuance';EXCEPTION WHEN insufficient_privilege THEN n:=n+1;END;
 BEGIN PERFORM wf_secure.equipment_validate_issuance('processing',3,null,false);RAISE EXCEPTION USING ERRCODE='ZX002',MESSAGE='FAIL missing qty';EXCEPTION WHEN SQLSTATE '22023' THEN n:=n+1;END;
 IF n<>14 THEN RAISE EXCEPTION 'FAIL count %',n;END IF;
END $test$;