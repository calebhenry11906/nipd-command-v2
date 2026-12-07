-- Catalog assertions only. Do not create policy receipts or unlock any routes.
DO $test$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM pg_class c JOIN pg_namespace s ON s.oid=c.relnamespace
 WHERE s.nspname='public' AND c.relname IN ('wf_policy_acknowledgment_requirements','wf_policy_acknowledgment_receipts')
 AND c.relrowsecurity AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid=c.oid)
 AND NOT has_table_privilege('anon',c.oid,'SELECT')
 AND NOT has_table_privilege('authenticated',c.oid,'INSERT')
 AND NOT has_table_privilege('authenticated',c.oid,'UPDATE')
 AND NOT has_table_privilege('authenticated',c.oid,'DELETE');
 IF n<>2 THEN RAISE EXCEPTION 'FAIL receipt/requirement direct access boundary';END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_constraint c WHERE c.conrelid='public.wf_policy_acknowledgment_receipts'::regclass AND c.contype='u' AND pg_get_constraintdef(c.oid)='UNIQUE (requirement_id)') THEN RAISE EXCEPTION 'FAIL receipt uniqueness';END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_constraint c WHERE c.conrelid='public.wf_policy_acknowledgment_requirements'::regclass AND c.contype='u' AND pg_get_constraintdef(c.oid)='UNIQUE (version_id, employee_id)') THEN RAISE EXCEPTION 'FAIL assignment uniqueness';END IF;
 SELECT count(*) INTO n FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace WHERE s.nspname='public' AND p.proname IN ('wf_offer_shift','wf_claim_shift','wf_decide_shift','wf_release_detail','wf_claim_detail','wf_decide_detail') AND NOT has_function_privilege('authenticated',p.oid,'execute') AND NOT has_function_privilege('anon',p.oid,'execute') AND NOT has_function_privilege('service_role',p.oid,'execute');
 IF n<>6 THEN RAISE EXCEPTION 'FAIL legacy transfer lock';END IF;
 IF EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace WHERE s.nspname IN ('public','wf_secure') AND p.prosecdef AND has_function_privilege('anon',p.oid,'execute')) THEN RAISE EXCEPTION 'FAIL anonymous privileged execution';END IF;
END $test$;