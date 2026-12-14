DO $test$ DECLARE b bytea:=convert_to('Fictional policy bytes','UTF8'); h text; BEGIN
 h:=encode(sha256(b),'hex');
 IF wf_secure.policy_document_bytes_match_candidate(h,b) IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL exact document';END IF;
 IF wf_secure.policy_document_bytes_match_candidate(h,b||decode('00','hex')) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL changed bytes';END IF;
 IF wf_secure.policy_document_bytes_match_candidate(null,b) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL null hash';END IF;
 IF wf_secure.policy_document_bytes_match_candidate(h,null) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL null bytes';END IF;
 IF wf_secure.policy_document_bytes_match_candidate(encode(sha256(''::bytea),'hex'),''::bytea) IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL empty document';END IF;
END $test$;