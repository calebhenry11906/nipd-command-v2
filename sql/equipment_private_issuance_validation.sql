-- Pure issuance validation, not authorization or operational issuance.
CREATE FUNCTION wf_secure.equipment_validate_issuance(p_state text,p_requested integer,p_issued integer,p_existing boolean) RETURNS boolean
 LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $f$
BEGIN
 IF p_state IS DISTINCT FROM 'processing' OR p_existing IS DISTINCT FROM false THEN RAISE EXCEPTION 'Request not eligible for issuance' USING ERRCODE='42501'; END IF;
 IF p_requested IS NULL OR p_requested NOT BETWEEN 1 AND 100 OR p_issued IS NULL OR p_issued NOT BETWEEN 1 AND p_requested THEN RAISE EXCEPTION 'Invalid issuance quantity' USING ERRCODE='22023'; END IF;
 RETURN true;
END $f$;
REVOKE ALL ON FUNCTION wf_secure.equipment_validate_issuance(text,integer,integer,boolean) FROM PUBLIC,anon,authenticated,service_role;
-- No issuance mutation: issuing authority and partial fulfillment policy not certified.
