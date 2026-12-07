-- Existing equipment workflow: private candidate persistence only, not an operational API.
-- Reviewer designations and signature/issuance authority remain subject to certification.
CREATE TABLE wf_secure.equipment_requests (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 agency_id uuid NOT NULL REFERENCES public.wf_agencies(id),
 employee_id uuid NOT NULL,
 request_type text NOT NULL CHECK(request_type IN ('New Equipment','Replacement Equipment','Repair Existing Equipment','Damaged Equipment','Lost Equipment','Additional Equipment','Size Exchange','Other')),
 item text NOT NULL CHECK(char_length(trim(item)) BETWEEN 1 AND 150),
 quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 100),
 description text NOT NULL CHECK(char_length(trim(description)) BETWEEN 10 AND 1000),
 size_text text, asset_reference text, condition_text text, return_item boolean NOT NULL DEFAULT false,
 signature_sha256 text NOT NULL CHECK(signature_sha256 ~ '^[0-9a-f]{64}$'),
 signed_at timestamptz NOT NULL DEFAULT now(),
 consent_statement text NOT NULL CHECK(char_length(trim(consent_statement)) BETWEEN 1 AND 2000),
 supervisor_id uuid NOT NULL, commander_id uuid NOT NULL, maintenance_id uuid NOT NULL,
 state text NOT NULL DEFAULT 'supervisor' CHECK(state IN ('supervisor','commander','maintenance','policy','processing','issued','denied','returned')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(agency_id,id),
 FOREIGN KEY(agency_id,employee_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,supervisor_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,commander_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,maintenance_id) REFERENCES public.wf_members(agency_id,user_id),
 CHECK(employee_id NOT IN (supervisor_id,commander_id,maintenance_id))
);
CREATE TABLE wf_secure.equipment_review_events (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 agency_id uuid NOT NULL, request_id uuid NOT NULL, request_version integer NOT NULL,
 actor_id uuid NOT NULL, stage text NOT NULL CHECK(stage IN ('supervisor','commander','maintenance')),
 decision text NOT NULL CHECK(decision IN ('approve','deny','return')),
 reason text NOT NULL CHECK(char_length(trim(reason)) BETWEEN 1 AND 1000),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(request_id,request_version,stage),
 FOREIGN KEY(agency_id,request_id) REFERENCES wf_secure.equipment_requests(agency_id,id),
 FOREIGN KEY(agency_id,actor_id) REFERENCES public.wf_members(agency_id,user_id)
);
CREATE TABLE wf_secure.equipment_issuance (
 request_id uuid PRIMARY KEY, agency_id uuid NOT NULL, issued_by uuid NOT NULL,
 quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 100),
 issued_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(agency_id,request_id) REFERENCES wf_secure.equipment_requests(agency_id,id),
 FOREIGN KEY(agency_id,issued_by) REFERENCES public.wf_members(agency_id,user_id)
);
ALTER TABLE wf_secure.equipment_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.equipment_review_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.equipment_issuance ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON wf_secure.equipment_requests,wf_secure.equipment_review_events,wf_secure.equipment_issuance FROM PUBLIC,anon,authenticated,service_role;
CREATE INDEX equipment_requests_agency_employee_idx ON wf_secure.equipment_requests(agency_id,employee_id);
CREATE FUNCTION wf_secure.equipment_next_stage(p_state text,p_decision text,p_same_reviewer boolean) RETURNS text
 LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $f$
BEGIN
 IF p_state IS NULL OR p_state NOT IN ('supervisor','commander','maintenance') OR p_decision IS NULL OR p_decision NOT IN ('approve','deny','return') OR p_same_reviewer IS NULL THEN
  RAISE EXCEPTION 'Invalid equipment review transition' USING ERRCODE='22023';
 END IF;
 IF p_decision='deny' THEN RETURN 'denied'; END IF;
 IF p_decision='return' THEN RETURN 'returned'; END IF;
 IF p_state='supervisor' THEN RETURN 'commander'; END IF;
 IF p_state='commander' THEN RETURN CASE WHEN p_same_reviewer THEN 'policy' ELSE 'maintenance' END; END IF;
 RETURN 'processing';
END $f$;
REVOKE ALL ON FUNCTION wf_secure.equipment_next_stage(text,text,boolean) FROM PUBLIC,anon,authenticated,service_role;
-- Private candidate reviewer, invoker only. No RPC wrapper or execute grants.
CREATE FUNCTION wf_secure.equipment_review_candidate(p_agency uuid,p_request uuid,p_version integer,p_decision text,p_reason text) RETURNS text
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE r wf_secure.equipment_requests%ROWTYPE; actor uuid:=auth.uid(); rank_name text; next_state text;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF p_version IS NULL OR char_length(trim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'Invalid review input' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM wf_secure.equipment_requests WHERE id=p_request AND agency_id=p_agency FOR UPDATE;
 IF NOT FOUND OR r.version<>p_version OR r.employee_id=actor OR r.state NOT IN ('supervisor','commander','maintenance') THEN RAISE EXCEPTION 'Review unavailable or stale' USING ERRCODE='42501'; END IF;
 SELECT m.rank INTO rank_name FROM public.wf_members m JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled JOIN public.wf_agencies g ON g.id=m.agency_id AND g.active WHERE m.agency_id=p_agency AND m.user_id=actor AND m.enabled;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled WHERE m.agency_id=p_agency AND m.user_id=r.employee_id AND m.enabled) OR
 (r.state='supervisor' AND (actor IS DISTINCT FROM r.supervisor_id OR rank_name NOT IN ('Sergeant','Lieutenant'))) OR
 (r.state='commander' AND (actor IS DISTINCT FROM r.commander_id OR rank_name<>'Captain')) OR
 (r.state='maintenance' AND (actor IS DISTINCT FROM r.maintenance_id OR rank_name<>'Captain' OR r.commander_id=r.maintenance_id)) THEN
 RAISE EXCEPTION 'Assigned qualified reviewer required' USING ERRCODE='42501'; END IF;
 next_state:=wf_secure.equipment_next_stage(r.state,p_decision,r.commander_id=r.maintenance_id);
 INSERT INTO wf_secure.equipment_review_events(agency_id,request_id,request_version,actor_id,stage,decision,reason) VALUES(p_agency,r.id,r.version,actor,r.state,p_decision,trim(p_reason));
 UPDATE wf_secure.equipment_requests SET state=next_state,version=version+1 WHERE id=r.id;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,actor,'equipment_request',r.id,'equipment_review_candidate',jsonb_build_object('stage',r.state,'next_state',next_state,'decision',p_decision));
 RETURN next_state;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.equipment_review_candidate(uuid,uuid,integer,text,text) FROM PUBLIC,anon,authenticated,service_role;
-- Policy receipt candidate: bind exact assignment, active signer and published version hash.
-- No public wrapper or executable grant. Consent wording and actual document delivery are not certified.
CREATE FUNCTION wf_secure.policy_receipt_candidate(p_agency uuid,p_requirement uuid,p_hash text,p_consent text,p_method text) RETURNS uuid
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE r public.wf_policy_acknowledgment_requirements%ROWTYPE; v public.wf_policy_versions%ROWTYPE; actor uuid:=auth.uid(); signer text; receipt uuid;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR char_length(trim(coalesce(p_consent,''))) NOT BETWEEN 1 AND 2000 OR char_length(trim(coalesce(p_method,''))) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'Invalid receipt inputs' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.wf_policy_acknowledgment_requirements WHERE id=p_requirement AND agency_id=p_agency FOR UPDATE;
 IF NOT FOUND OR r.status<>'assigned' THEN RAISE EXCEPTION 'Assignment unavailable' USING ERRCODE='42501'; END IF;
 SELECT d.full_name INTO signer FROM public.wf_personnel_directory d JOIN public.wf_members m ON m.agency_id=d.agency_id AND m.user_id=d.auth_user_id AND m.enabled JOIN public.staff_access s ON s.user_id=m.user_id AND s.enabled JOIN public.wf_agencies g ON g.id=d.agency_id AND g.active WHERE d.id=r.employee_id AND d.agency_id=p_agency AND d.auth_user_id=actor AND d.active AND NOT d.is_demo;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned employee required' USING ERRCODE='42501'; END IF;
 SELECT pv.* INTO v FROM public.wf_policy_versions pv JOIN public.wf_policy_documents d ON d.id=pv.policy_id WHERE pv.id=r.version_id AND d.agency_id=p_agency AND d.status='published' AND pv.status='published' AND pv.requires_acknowledgment AND pv.approved_by IS NOT NULL AND pv.published_at IS NOT NULL AND pv.document_storage_path IS NOT NULL FOR SHARE OF pv,d;
 IF NOT FOUND OR v.document_sha256 IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'Published document version mismatch' USING ERRCODE='42501'; END IF;
 INSERT INTO public.wf_policy_acknowledgment_receipts(requirement_id,signed_by,document_sha256,signature_method,consent_statement,employee_name_at_signing) VALUES(r.id,actor,v.document_sha256,trim(p_method),trim(p_consent),signer) RETURNING id INTO receipt;
 UPDATE public.wf_policy_acknowledgment_requirements SET status='completed' WHERE id=r.id;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,actor,'policy_acknowledgment',r.id,'policy_receipt_candidate',jsonb_build_object('receipt_id',receipt,'version_id',v.id,'document_sha256',v.document_sha256));
 RETURN receipt;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.policy_receipt_candidate(uuid,uuid,text,text,text) FROM PUBLIC,anon,authenticated,service_role;
