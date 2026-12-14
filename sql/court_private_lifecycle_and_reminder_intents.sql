-- Private lifecycle and reminder intents only. No worker or operational grants.
CREATE TABLE wf_secure.court_subpoena_changes(
 previous_id uuid PRIMARY KEY, agency_id uuid NOT NULL, officer_id uuid NOT NULL,
 replacement_id uuid UNIQUE, kind text NOT NULL CHECK(kind IN ('cancelled','rescheduled')),
 changed_by uuid NOT NULL, reason text NOT NULL CHECK(char_length(trim(reason)) BETWEEN 1 AND 500),
 changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK((kind='cancelled' AND replacement_id IS NULL) OR (kind='rescheduled' AND replacement_id IS NOT NULL AND replacement_id<>previous_id)),
 FOREIGN KEY(agency_id,previous_id,officer_id) REFERENCES wf_secure.court_subpoenas(agency_id,id,officer_id),
 FOREIGN KEY(agency_id,replacement_id,officer_id) REFERENCES wf_secure.court_subpoenas(agency_id,id,officer_id),
 FOREIGN KEY(agency_id,changed_by) REFERENCES public.wf_members(agency_id,user_id)
);
CREATE TABLE wf_secure.court_reminder_intents(
 subpoena_id uuid NOT NULL, agency_id uuid NOT NULL, officer_id uuid NOT NULL,
 reminder_key text NOT NULL CHECK(reminder_key IN ('entry','7d','3d','24h','2h')),
 due_at timestamptz NOT NULL, cancelled_at timestamptz,
 PRIMARY KEY(subpoena_id,reminder_key),
 FOREIGN KEY(agency_id,subpoena_id,officer_id) REFERENCES wf_secure.court_subpoenas(agency_id,id,officer_id)
);
ALTER TABLE wf_secure.court_subpoena_changes ENABLE ROW LEVEL SECURITY;
ALTER TABLE wf_secure.court_reminder_intents ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON wf_secure.court_subpoena_changes,wf_secure.court_reminder_intents FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION wf_secure.court_plan_candidate(p_id uuid) RETURNS void
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE r wf_secure.court_subpoenas%ROWTYPE;
BEGIN
 SELECT * INTO r FROM wf_secure.court_subpoenas WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM wf_secure.court_subpoena_changes WHERE previous_id=p_id) OR r.hearing_at<=clock_timestamp() THEN RAISE EXCEPTION 'Appearance not active' USING ERRCODE='42501';END IF;
 INSERT INTO wf_secure.court_reminder_intents(subpoena_id,agency_id,officer_id,reminder_key,due_at)
 SELECT r.id,r.agency_id,r.officer_id,k,d FROM (SELECT 'entry'::text k,r.entered_at d UNION ALL SELECT reminder_key,due_at FROM wf_secure.court_reminder_preview(r.hearing_at,r.entered_at)) v
 ON CONFLICT(subpoena_id,reminder_key) DO NOTHING;
END $f$;
CREATE OR REPLACE FUNCTION wf_secure.court_enter_candidate(p_agency uuid,p_officer uuid,p_case text,p_court text,p_hearing timestamptz) RETURNS uuid
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); rid uuid;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) OR NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_access WHERE agency_id=p_agency AND user_id=a AND can_enter) OR NOT wf_secure.court_member_candidate(p_agency,p_officer) THEN RAISE EXCEPTION 'Authorized records entry required' USING ERRCODE='42501'; END IF;
 IF p_case IS NULL OR char_length(trim(p_case)) NOT BETWEEN 1 AND 80 OR p_court IS NULL OR p_court NOT IN ('district','city') OR p_hearing IS NULL OR NOT isfinite(p_hearing) OR p_hearing<=clock_timestamp() THEN RAISE EXCEPTION 'Valid future hearing and case reference required' USING ERRCODE='22023'; END IF;
 INSERT INTO wf_secure.court_subpoenas(agency_id,officer_id,entered_by,case_number,court_type,hearing_at) VALUES(p_agency,p_officer,a,trim(p_case),p_court,p_hearing) RETURNING id INTO rid;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,a,'court_subpoena',rid,'court_entry_candidate','{}'::jsonb);
 PERFORM wf_secure.court_plan_candidate(rid);
 RETURN rid;
END $f$;
CREATE OR REPLACE FUNCTION wf_secure.court_acknowledge_candidate(p_agency uuid,p_id uuid,p_typed_name text,p_confirm boolean) RETURNS timestamptz
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); r wf_secure.court_subpoenas%ROWTYPE; signed timestamptz;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) THEN RAISE EXCEPTION 'Active agency membership required' USING ERRCODE='42501';END IF;
 SELECT * INTO r FROM wf_secure.court_subpoenas WHERE id=p_id AND agency_id=p_agency AND officer_id=a FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned officer required' USING ERRCODE='42501';END IF;
 IF EXISTS(SELECT 1 FROM wf_secure.court_subpoena_changes WHERE previous_id=r.id) OR r.hearing_at<=clock_timestamp() THEN RAISE EXCEPTION 'Appearance no longer active' USING ERRCODE='42501';END IF;
 IF p_confirm IS DISTINCT FROM true OR p_typed_name IS NULL OR char_length(trim(p_typed_name)) NOT BETWEEN 1 AND 150 THEN RAISE EXCEPTION 'Explicit receipt acknowledgment required' USING ERRCODE='22023';END IF;
 INSERT INTO wf_secure.court_subpoena_receipts(subpoena_id,agency_id,officer_id,typed_name,consent_text,acknowledged_snapshot)
 VALUES(r.id,p_agency,a,trim(p_typed_name),'Candidate: I acknowledge receipt of the listed court appearance information.',jsonb_build_object('case_number',r.case_number,'court_type',r.court_type,'hearing_at',r.hearing_at))
 RETURNING signed_at INTO signed;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,a,'court_subpoena',r.id,'court_receipt_candidate',jsonb_build_object('signed_at',signed));
 RETURN signed;
END $f$;
CREATE OR REPLACE FUNCTION wf_secure.court_calendar_candidate(p_agency uuid,p_all boolean,p_from timestamptz,p_to timestamptz) RETURNS jsonb
 LANGUAGE plpgsql STABLE SET search_path='' AS $f$
DECLARE a uuid:=auth.uid();
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) OR p_all IS NULL OR (p_all AND NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_access WHERE agency_id=p_agency AND user_id=a AND can_view_all)) THEN RAISE EXCEPTION 'Calendar scope not authorized' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_to IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_to) OR p_to<=p_from OR p_to-p_from>interval '366 days' THEN RAISE EXCEPTION 'Invalid calendar range' USING ERRCODE='22023';END IF;
 RETURN (SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'officer_id',s.officer_id,'officer',m.display_label,'case_number',s.case_number,'court_type',s.court_type,'hearing_at',s.hearing_at,'entered_at',s.entered_at,'signed_at',r.signed_at,'status',coalesce(ch.kind,'scheduled'),'replacement_id',ch.replacement_id) ORDER BY s.hearing_at,s.id),'[]'::jsonb)
 FROM wf_secure.court_subpoenas s JOIN public.staff_access m ON m.user_id=s.officer_id LEFT JOIN wf_secure.court_subpoena_receipts r ON r.subpoena_id=s.id AND r.agency_id=s.agency_id
 LEFT JOIN wf_secure.court_subpoena_changes ch ON ch.previous_id=s.id AND ch.agency_id=s.agency_id
 WHERE s.agency_id=p_agency AND (p_all OR s.officer_id=a) AND s.hearing_at>=p_from AND s.hearing_at<p_to);
END $f$;
CREATE FUNCTION wf_secure.court_change_candidate(p_agency uuid,p_id uuid,p_kind text,p_hearing timestamptz,p_reason text) RETURNS uuid
 LANGUAGE plpgsql SET search_path='' AS $f$
DECLARE a uuid:=auth.uid(); r wf_secure.court_subpoenas%ROWTYPE; next_id uuid;
BEGIN
 PERFORM wf_secure.wf_require_aal2();
 IF NOT wf_secure.court_member_candidate(p_agency,a) OR NOT EXISTS(SELECT 1 FROM wf_secure.court_subpoena_access WHERE agency_id=p_agency AND user_id=a AND can_enter) THEN RAISE EXCEPTION 'Authorized records entry required' USING ERRCODE='42501';END IF;
 IF p_kind IS NULL OR p_kind NOT IN ('cancelled','rescheduled') OR char_length(trim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 500 OR (p_kind='cancelled' AND p_hearing IS NOT NULL) OR (p_kind='rescheduled' AND (p_hearing IS NULL OR NOT isfinite(p_hearing) OR p_hearing<=clock_timestamp())) THEN RAISE EXCEPTION 'Invalid change request' USING ERRCODE='22023';END IF;
 SELECT * INTO r FROM wf_secure.court_subpoenas WHERE agency_id=p_agency AND id=p_id FOR UPDATE;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM wf_secure.court_subpoena_changes WHERE previous_id=p_id) THEN RAISE EXCEPTION 'Appearance unavailable or already changed' USING ERRCODE='42501';END IF;
 IF p_kind='rescheduled' THEN
 IF p_hearing=r.hearing_at THEN RAISE EXCEPTION 'New hearing must differ' USING ERRCODE='22023';END IF;
 next_id:=wf_secure.court_enter_candidate(p_agency,r.officer_id,r.case_number,r.court_type,p_hearing);
 END IF;
 INSERT INTO wf_secure.court_subpoena_changes(previous_id,agency_id,officer_id,replacement_id,kind,changed_by,reason) VALUES(r.id,p_agency,r.officer_id,next_id,p_kind,a,trim(p_reason));
 UPDATE wf_secure.court_reminder_intents SET cancelled_at=clock_timestamp() WHERE subpoena_id=r.id AND cancelled_at IS NULL;
 INSERT INTO public.wf_audit(agency_id,actor_id,target_type,target_id,action,changes) VALUES(p_agency,a,'court_subpoena',r.id,'court_change_candidate',jsonb_build_object('kind',p_kind,'replacement_id',next_id));
 RETURN next_id;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.court_plan_candidate(uuid),wf_secure.court_change_candidate(uuid,uuid,text,timestamptz,text),wf_secure.court_enter_candidate(uuid,uuid,text,text,timestamptz),wf_secure.court_acknowledge_candidate(uuid,uuid,text,boolean),wf_secure.court_calendar_candidate(uuid,boolean,timestamptz,timestamptz) FROM PUBLIC,anon,authenticated,service_role;
