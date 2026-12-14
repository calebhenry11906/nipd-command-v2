-- Explicit candidate routing configuration; no actual assignments or API grants.
CREATE TABLE wf_secure.equipment_candidate_routes(
 agency_id uuid NOT NULL, employee_id uuid NOT NULL, supervisor_id uuid NOT NULL, commander_id uuid NOT NULL, maintenance_id uuid NOT NULL,
 PRIMARY KEY(agency_id,employee_id),
 FOREIGN KEY(agency_id,employee_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,supervisor_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,commander_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,maintenance_id) REFERENCES public.wf_members(agency_id,user_id),
 CHECK(employee_id NOT IN (supervisor_id,commander_id,maintenance_id))
);
CREATE TABLE wf_secure.equipment_submission_receipts(
 request_id uuid PRIMARY KEY, agency_id uuid NOT NULL, employee_id uuid NOT NULL, submission_nonce uuid NOT NULL,
 signed_name text NOT NULL, signed_at timestamptz NOT NULL, snapshot jsonb NOT NULL,
 UNIQUE(agency_id,employee_id,submission_nonce),
 FOREIGN KEY(agency_id,request_id) REFERENCES wf_secure.equipment_requests(agency_id,id),
 FOREIGN KEY(agency_id,employee_id) REFERENCES public.wf_members(agency_id,user_id)
);
ALTER TABLE wf_secure.equipment_candidate_routes ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.equipment_submission_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON wf_secure.equipment_candidate_routes,wf_secure.equipment_submission_receipts FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION wf_secure.equipment_submit_candidate(p_agency uuid,p_nonce uuid,p_type text,p_item text,p_quantity integer,p_description text,p_name text,p_consent text,p_confirm boolean) RETURNS uuid
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE actor uuid:=auth.uid(); rt wf_secure.equipment_candidate_routes%ROWTYPE; rid uuid; stamp timestamptz:=clock_timestamp(); snap jsonb;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF p_nonce IS NULL OR p_confirm IS DISTINCT FROM true OR p_type IS NULL OR p_type NOT IN ('New Equipment','Replacement Equipment','Repair Existing Equipment','Damaged Equipment','Lost Equipment','Additional Equipment','Size Exchange','Other') OR char_length(trim(coalesce(p_item,''))) NOT BETWEEN 1 AND 150 OR p_quantity IS NULL OR p_quantity NOT BETWEEN 1 AND 100 OR char_length(trim(coalesce(p_description,''))) NOT BETWEEN 10 AND 1000 OR char_length(trim(coalesce(p_name,''))) NOT BETWEEN 1 AND 150 OR char_length(trim(coalesce(p_consent,''))) NOT BETWEEN 1 AND 2000 THEN RAISE EXCEPTION 'Invalid equipment submission' USING ERRCODE='22023';END IF;
 SELECT * INTO rt FROM wf_secure.equipment_candidate_routes WHERE agency_id=p_agency AND employee_id=actor FOR SHARE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.wf_agencies g ON g.id=m.agency_id AND g.active JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=actor AND m.enabled)
 OR NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=rt.supervisor_id AND m.enabled AND m.rank IN ('Sergeant','Lieutenant'))
 OR NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=rt.commander_id AND m.enabled AND m.rank='Captain')
 OR NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=rt.maintenance_id AND m.enabled AND m.rank='Captain')
 THEN RAISE EXCEPTION 'Certified candidate route required' USING ERRCODE='42501';END IF;
 snap:=jsonb_build_object('agency_id',p_agency,'employee_id',actor,'nonce',p_nonce,'request_type',p_type,'item',trim(p_item),'quantity',p_quantity,'description',trim(p_description),'signed_name',trim(p_name),'consent',trim(p_consent),'signed_at',stamp,'supervisor_id',rt.supervisor_id,'commander_id',rt.commander_id,'maintenance_id',rt.maintenance_id);
 INSERT INTO wf_secure.equipment_requests(agency_id,employee_id,request_type,item,quantity,description,signature_sha256,signed_at,consent_statement,supervisor_id,commander_id,maintenance_id)
 VALUES(p_agency,actor,p_type,trim(p_item),p_quantity,trim(p_description),encode(sha256(convert_to(snap::text,'UTF8')),'hex'),stamp,trim(p_consent),rt.supervisor_id,rt.commander_id,rt.maintenance_id) RETURNING id INTO rid;
 INSERT INTO wf_secure.equipment_submission_receipts(request_id,agency_id,employee_id,submission_nonce,signed_name,signed_at,snapshot) VALUES(rid,p_agency,actor,p_nonce,trim(p_name),stamp,snap);
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,actor,'equipment_request',rid,'equipment_submission_candidate','{}'::jsonb);
 RETURN rid;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.equipment_submit_candidate(uuid,uuid,text,text,integer,text,text,text,boolean) FROM PUBLIC,anon,authenticated,service_role;
-- Digest binds exact submitted data; does not certify legal signature or approved consent.
