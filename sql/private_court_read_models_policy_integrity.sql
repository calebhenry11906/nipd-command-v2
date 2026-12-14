-- Locked calendar read models. Scope enforcement stays in the private calendar candidate.
CREATE FUNCTION wf_secure.court_filter_candidate(p_agency uuid,p_all boolean,p_from timestamptz,p_to timestamptz,p_court text,p_search text,p_history boolean) RETURNS jsonb
 LANGUAGE plpgsql STABLE SET search_path='' AS $f$
DECLARE rows jsonb;
BEGIN
 rows:=wf_secure.court_calendar_candidate(p_agency,p_all,p_from,p_to);
 IF p_history IS NULL OR (p_court IS NOT NULL AND p_court NOT IN ('district','city')) OR char_length(coalesce(p_search,''))>150 THEN RAISE EXCEPTION 'Invalid court filter' USING ERRCODE='22023';END IF;
 RETURN (SELECT coalesce(jsonb_agg(x.row ORDER BY x.ord),'[]'::jsonb) FROM jsonb_array_elements(rows) WITH ORDINALITY x(row,ord)
 WHERE (p_history OR x.row->>'status'='scheduled') AND (p_court IS NULL OR x.row->>'court_type'=p_court)
 AND (coalesce(trim(p_search),'')='' OR strpos(lower(x.row->>'officer'),lower(trim(p_search)))>0 OR strpos(lower(x.row->>'case_number'),lower(trim(p_search)))>0));
END $f$;
CREATE FUNCTION wf_secure.court_dashboard_candidate(p_agency uuid) RETURNS jsonb
 LANGUAGE plpgsql STABLE SET search_path='' AS $f$
DECLARE rows jsonb;
BEGIN
 rows:=wf_secure.court_filter_candidate(p_agency,false,now(),now()+interval '30 days',null,null,false);
 RETURN jsonb_build_object('upcoming',jsonb_array_length(rows),'unsigned',(SELECT count(*) FROM jsonb_array_elements(rows) r WHERE r->>'signed_at' IS NULL),'next_hearing',(SELECT min((r->>'hearing_at')::timestamptz) FROM jsonb_array_elements(rows) r),'activation_locked',true);
END $f$;
REVOKE ALL ON FUNCTION wf_secure.court_filter_candidate(uuid,boolean,timestamptz,timestamptz,text,text,boolean),wf_secure.court_dashboard_candidate(uuid) FROM PUBLIC,anon,authenticated,service_role;
-- Exact byte integrity validation. Caller must obtain bytes from approved private storage later.
CREATE FUNCTION wf_secure.policy_document_bytes_match_candidate(p_hash text,p_bytes bytea) RETURNS boolean
 LANGUAGE sql IMMUTABLE SET search_path='' AS $f$
 SELECT coalesce(p_hash ~ '^[0-9a-f]{64}$' AND octet_length(p_bytes)>0 AND encode(sha256(p_bytes),'hex')=p_hash,false)
$f$;
REVOKE ALL ON FUNCTION wf_secure.policy_document_bytes_match_candidate(text,bytea) FROM PUBLIC,anon,authenticated,service_role;
