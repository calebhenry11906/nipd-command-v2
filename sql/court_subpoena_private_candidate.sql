-- New explicitly requested module; private staging candidate only.
-- No real case information, grants, notification worker or legal-service claim.
CREATE TABLE wf_secure.court_subpoena_access (
 agency_id uuid NOT NULL, user_id uuid NOT NULL,
 can_enter boolean NOT NULL DEFAULT false, can_view_all boolean NOT NULL DEFAULT false,
 PRIMARY KEY(agency_id,user_id),
 FOREIGN KEY(agency_id,user_id) REFERENCES public.wf_members(agency_id,user_id)
);
CREATE TABLE wf_secure.court_subpoenas (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 agency_id uuid NOT NULL, officer_id uuid NOT NULL, entered_by uuid NOT NULL,
 case_number text NOT NULL CHECK(char_length(trim(case_number)) BETWEEN 1 AND 80),
 court_type text NOT NULL CHECK(court_type IN ('district','city')),
 hearing_at timestamptz NOT NULL CHECK(isfinite(hearing_at)),
 entered_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE(agency_id,id,officer_id),
 UNIQUE(agency_id,officer_id,case_number,court_type,hearing_at),
 FOREIGN KEY(agency_id,officer_id) REFERENCES public.wf_members(agency_id,user_id),
 FOREIGN KEY(agency_id,entered_by) REFERENCES public.wf_members(agency_id,user_id)
);
CREATE TABLE wf_secure.court_subpoena_receipts (
 subpoena_id uuid PRIMARY KEY, agency_id uuid NOT NULL, officer_id uuid NOT NULL,
 typed_name text NOT NULL CHECK(char_length(trim(typed_name)) BETWEEN 1 AND 150),
 signed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 consent_text text NOT NULL,
 acknowledged_snapshot jsonb NOT NULL,
 FOREIGN KEY(agency_id,subpoena_id,officer_id) REFERENCES wf_secure.court_subpoenas(agency_id,id,officer_id)
);
ALTER TABLE wf_secure.court_subpoena_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.court_subpoenas ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.court_subpoena_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON wf_secure.court_subpoena_access,wf_secure.court_subpoenas,wf_secure.court_subpoena_receipts FROM PUBLIC,anon,authenticated,service_role;
CREATE INDEX court_subpoenas_agency_date_idx ON wf_secure.court_subpoenas(agency_id,hearing_at);
CREATE FUNCTION wf_secure.court_member_candidate(p_agency uuid,p_user uuid) RETURNS boolean
 LANGUAGE sql STABLE SET search_path='' AS $f$
 SELECT EXISTS(SELECT 1 FROM public.wf_members m JOIN public.wf_agencies g ON g.id=m.agency_id AND g.active JOIN public.staff_access a ON a.user_id=m.user_id AND a.enabled WHERE m.agency_id=p_agency AND m.user_id=p_user AND m.enabled)
$f$;
CREATE FUNCTION wf_secure.court_enter_candidate(p_agency uuid,p_officer uuid,p_case text,p_court text,p_hearing timestamptz) RETURNS uuid
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); rid uuid;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) OR NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_access WHERE agency_id=p_agency AND user_id=a AND can_enter) OR NOT wf_secure.court_member_candidate(p_agency,p_officer) THEN RAISE EXCEPTION 'Authorized records entry required' USING ERRCODE='42501'; END IF;
 IF p_case IS NULL OR char_length(trim(p_case)) NOT BETWEEN 1 AND 80 OR p_court IS NULL OR p_court NOT IN ('district','city') OR p_hearing IS NULL OR NOT isfinite(p_hearing) OR p_hearing<=clock_timestamp() THEN RAISE EXCEPTION 'Valid future hearing and case reference required' USING ERRCODE='22023'; END IF;
 INSERT INTO wf_secure.court_subpoenas(agency_id,officer_id,entered_by,case_number,court_type,hearing_at) VALUES(p_agency,p_officer,a,trim(p_case),p_court,p_hearing) RETURNING id INTO rid;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,a,'court_subpoena',rid,'court_entry_candidate','{}'::jsonb);
 RETURN rid;
END $f$;
CREATE FUNCTION wf_secure.court_acknowledge_candidate(p_agency uuid,p_id uuid,p_typed_name text,p_confirm boolean) RETURNS timestamptz
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); r wf_secure.court_subpoenas%ROWTYPE; signed timestamptz;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) THEN RAISE EXCEPTION 'Active agency membership required' USING ERRCODE='42501';END IF;
 SELECT * INTO r FROM wf_secure.court_subpoenas WHERE id=p_id AND agency_id=p_agency AND officer_id=a FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned officer required' USING ERRCODE='42501';END IF;
 IF p_confirm IS DISTINCT FROM true OR p_typed_name IS NULL OR char_length(trim(p_typed_name)) NOT BETWEEN 1 AND 150 THEN RAISE EXCEPTION 'Explicit receipt acknowledgment required' USING ERRCODE='22023';END IF;
 INSERT INTO wf_secure.court_subpoena_receipts(subpoena_id,agency_id,officer_id,typed_name,consent_text,acknowledged_snapshot)
 VALUES(r.id,p_agency,a,trim(p_typed_name),'Candidate: I acknowledge receipt of the listed court appearance information.',jsonb_build_object('case_number',r.case_number,'court_type',r.court_type,'hearing_at',r.hearing_at))
 RETURNING signed_at INTO signed;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,a,'court_subpoena',r.id,'court_receipt_candidate',jsonb_build_object('signed_at',signed));
 RETURN signed;
END $f$;
CREATE FUNCTION wf_secure.court_calendar_candidate(p_agency uuid,p_all boolean,p_from timestamptz,p_to timestamptz) RETURNS jsonb
 LANGUAGE plpgsql STABLE SET search_path='' AS $f$
DECLARE a uuid:=auth.uid();
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) OR p_all IS NULL OR (p_all AND NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_access WHERE agency_id=p_agency AND user_id=a AND can_view_all)) THEN RAISE EXCEPTION 'Calendar scope not authorized' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_to IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_to) OR p_to<=p_from OR p_to-p_from>interval '366 days' THEN RAISE EXCEPTION 'Invalid calendar range' USING ERRCODE='22023';END IF;
 RETURN (SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'officer_id',s.officer_id,'officer',m.display_label,'case_number',s.case_number,'court_type',s.court_type,'hearing_at',s.hearing_at,'entered_at',s.entered_at,'signed_at',r.signed_at) ORDER BY s.hearing_at,s.id),'[]'::jsonb)
 FROM wf_secure.court_subpoenas s JOIN public.staff_access m ON m.user_id=s.officer_id LEFT JOIN wf_secure.court_subpoena_receipts r ON r.subpoena_id=s.id AND r.agency_id=s.agency_id
 WHERE s.agency_id=p_agency AND (p_all OR s.officer_id=a) AND s.hearing_at>=p_from AND s.hearing_at<p_to);
END $f$;
-- Proposed reminder cadence only: exact 7d, 3d, 24h and 2h before appearance.
-- No messages are created or sent. Final schedule and rescheduling rules need approval.
CREATE FUNCTION wf_secure.court_reminder_preview(p_hearing timestamptz,p_entered timestamptz) RETURNS TABLE(reminder_key text,due_at timestamptz)
 LANGUAGE sql IMMUTABLE SET search_path='' AS $f$
 SELECT v.k,p_hearing-v.delta FROM (VALUES('7d',interval '168 hours'),('3d',interval '72 hours'),('24h',interval '24 hours'),('2h',interval '2 hours')) v(k,delta)
 WHERE isfinite(p_hearing) AND isfinite(p_entered) AND p_hearing-v.delta>=p_entered ORDER BY p_hearing-v.delta
$f$;
REVOKE ALL ON FUNCTION wf_secure.court_member_candidate(uuid,uuid),wf_secure.court_enter_candidate(uuid,uuid,text,text,timestamptz),wf_secure.court_acknowledge_candidate(uuid,uuid,text,boolean),wf_secure.court_calendar_candidate(uuid,boolean,timestamptz,timestamptz),wf_secure.court_reminder_preview(timestamptz,timestamptz) FROM PUBLIC,anon,authenticated,service_role;
