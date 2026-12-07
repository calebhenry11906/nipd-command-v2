-- Private invoker candidate tests, simulated claims, all fixtures rolled back.
DO $test$
DECLARE a uuid:=gen_random_uuid(); a2 uuid:=gen_random_uuid(); o uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); m uuid:=gen_random_uuid(); os uuid:=gen_random_uuid(); ss uuid:=gen_random_uuid(); cs uuid:=gen_random_uuid(); ms uuid:=gen_random_uuid(); person uuid:=gen_random_uuid(); doc uuid:=gen_random_uuid(); ver uuid:=gen_random_uuid(); req uuid:=gen_random_uuid(); eq uuid; eq2 uuid; rec uuid; passed int:=0;
BEGIN
 BEGIN
 INSERT INTO public.wf_agencies(id,name,active) VALUES(a,'Synthetic equipment policy',true),(a2,'Synthetic equipment policy external',true);
 INSERT INTO auth.users(id,email) SELECT x,x::text||'@example.invalid' FROM unnest(array[o,s,c,m]) x;
 INSERT INTO auth.sessions(id,user_id) VALUES(os,o),(ss,s),(cs,c),(ms,m);
 INSERT INTO public.staff_access(user_id,display_label,division,rank,enabled) VALUES(o,'Fictional officer','Patrol','Officer',true),(s,'Fictional supervisor','Patrol','Sergeant',true),(c,'Fictional commander','Patrol','Captain',true),(m,'Fictional maintenance','Records & Maintenance','Captain',true);
 INSERT INTO public.wf_members(agency_id,user_id,rank,division,shift_name,enabled) VALUES(a,o,'Officer','Patrol','Alpha',true),(a,s,'Sergeant','Patrol','Alpha',true),(a,c,'Captain','Patrol',null,true),(a,m,'Captain','Records & Maintenance',null,true),(a2,s,'Sergeant','Patrol','Alpha',true);
 INSERT INTO public.wf_personnel_directory(id,agency_id,auth_user_id,full_name,rank,division,active,is_demo) VALUES(person,a,o,'Fictional employee','Officer','Patrol',true,false);
 INSERT INTO wf_secure.equipment_requests(agency_id,employee_id,request_type,item,quantity,description,signature_sha256,consent_statement,supervisor_id,commander_id,maintenance_id) VALUES(a,o,'New Equipment','Fictional shirt',1,'Fictional request only',repeat('0',64),'Fictional consent only',s,c,m) RETURNING id INTO eq;
 INSERT INTO wf_secure.equipment_requests(agency_id,employee_id,request_type,item,quantity,description,signature_sha256,consent_statement,supervisor_id,commander_id,maintenance_id) VALUES(a,o,'New Equipment','Fictional shirt',1,'Fictional request only',repeat('0',64),'Fictional consent only',s,c,c) RETURNING id INTO eq2;
 INSERT INTO public.wf_policy_documents(id,agency_id,policy_number,title,status,visibility) VALUES(doc,a,'FICTIONAL-001','Fictional policy','published','assigned_only');
 INSERT INTO public.wf_policy_versions(id,policy_id,version_label,status,document_storage_path,document_sha256,published_at,approved_by,requires_acknowledgment) VALUES(ver,doc,'1','published','fictional/not-a-file.pdf',repeat('a',64),now(),c,true);
 INSERT INTO public.wf_policy_acknowledgment_requirements(id,agency_id,version_id,employee_id,status) VALUES(req,a,ver,person,'assigned');
 perform set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 begin perform wf_secure.equipment_review_candidate(a,eq,1,'approve','Fictional self review');raise exception using errcode='ZX002',message='FAIL self approval';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform wf_secure.policy_receipt_candidate(a,req,repeat('b',64),'Fictional consent','test-only');raise exception using errcode='ZX002',message='FAIL wrong hash';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform wf_secure.policy_receipt_candidate(a,req,repeat('a',64),null,'test-only');raise exception using errcode='ZX002',message='FAIL missing consent';exception when sqlstate '22023' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',cs,'role','authenticated')::text,true);
 begin perform wf_secure.equipment_review_candidate(a,eq,1,'approve','Fictional wrong stage');raise exception using errcode='ZX002',message='FAIL commander first';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform wf_secure.policy_receipt_candidate(a,req,repeat('a',64),'Fictional consent','test-only');raise exception using errcode='ZX002',message='FAIL wrong signer';exception when sqlstate '42501' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',s,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ss,'role','authenticated')::text,true);
 begin perform wf_secure.equipment_review_candidate(a2,eq,1,'approve','Fictional cross agency');raise exception using errcode='ZX002',message='FAIL cross agency';exception when sqlstate '42501' then passed:=passed+1;end;
 begin perform wf_secure.equipment_review_candidate(a,eq,1,null,'Fictional null');raise exception using errcode='ZX002',message='FAIL null decision';exception when sqlstate '22023' then passed:=passed+1;end;
 IF wf_secure.equipment_review_candidate(a,eq,1,'approve','Fictional supervisor') IS DISTINCT FROM 'commander' THEN RAISE EXCEPTION 'FAIL supervisor'; END IF;passed:=passed+1;
 begin perform wf_secure.equipment_review_candidate(a,eq,1,'approve','Fictional replay');raise exception using errcode='ZX002',message='FAIL stale version';exception when sqlstate '42501' then passed:=passed+1;end;
 IF wf_secure.equipment_review_candidate(a,eq2,1,'approve','Fictional supervisor') IS DISTINCT FROM 'commander' THEN RAISE EXCEPTION 'FAIL second supervisor'; END IF;passed:=passed+1;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',cs,'role','authenticated')::text,true);
 IF wf_secure.equipment_review_candidate(a,eq,2,'approve','Fictional commander') IS DISTINCT FROM 'maintenance' THEN RAISE EXCEPTION 'FAIL commander'; END IF;passed:=passed+1;
 IF wf_secure.equipment_review_candidate(a,eq2,2,'approve','Fictional same reviewer') IS DISTINCT FROM 'policy' THEN RAISE EXCEPTION 'FAIL policy pause'; END IF;passed:=passed+1;
 begin perform wf_secure.equipment_review_candidate(a,eq2,3,'approve','Fictional bypass');raise exception using errcode='ZX002',message='FAIL policy pause bypass';exception when sqlstate '42501' then passed:=passed+1;end;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',m,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',ms,'role','authenticated')::text,true);
 IF wf_secure.equipment_review_candidate(a,eq,3,'approve','Fictional final reviewer') IS DISTINCT FROM 'processing' THEN RAISE EXCEPTION 'FAIL maintenance'; END IF;passed:=passed+1;
 IF EXISTS(SELECT 1 FROM wf_secure.equipment_issuance WHERE request_id=eq) THEN RAISE EXCEPTION 'FAIL approval is issuance'; END IF;passed:=passed+1;
 IF (SELECT count(*) FROM wf_secure.equipment_review_events WHERE request_id=eq)<>3 THEN RAISE EXCEPTION 'FAIL review history'; END IF;passed:=passed+1;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',o,'aal','aal2','exp',extract(epoch from now()+interval '1 hour')::bigint,'session_id',os,'role','authenticated')::text,true);
 rec:=wf_secure.policy_receipt_candidate(a,req,repeat('a',64),'Fictional consent only','test-only');
 IF NOT EXISTS(SELECT 1 FROM public.wf_policy_acknowledgment_receipts WHERE id=rec AND signed_by=o AND requirement_id=req AND document_sha256=repeat('a',64)) THEN RAISE EXCEPTION 'FAIL receipt binding';END IF;passed:=passed+1;
 IF NOT EXISTS(SELECT 1 FROM public.wf_policy_acknowledgment_requirements WHERE id=req AND status='completed') THEN RAISE EXCEPTION 'FAIL status';END IF;passed:=passed+1;
 begin perform wf_secure.policy_receipt_candidate(a,req,repeat('a',64),'Fictional consent','test-only');raise exception using errcode='ZX002',message='FAIL duplicate receipt';exception when sqlstate '42501' then passed:=passed+1;end;
 IF NOT EXISTS(SELECT 1 FROM public.wf_audit WHERE agency_id=a AND target_id=req AND actor_id=o AND action='policy_receipt_candidate') THEN RAISE EXCEPTION 'FAIL receipt audit';END IF;passed:=passed+1;
 IF EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='wf_secure' AND p.proname IN ('equipment_next_stage','equipment_review_candidate','policy_receipt_candidate') AND (has_function_privilege('anon',p.oid,'execute') OR has_function_privilege('authenticated',p.oid,'execute') OR has_function_privilege('service_role',p.oid,'execute'))) THEN RAISE EXCEPTION 'FAIL function exposure'; END IF;passed:=passed+1;
 IF passed<>21 THEN RAISE EXCEPTION 'FAIL count %',passed;END IF;
 RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='Rollback fixtures';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{}',true);
END $test$;