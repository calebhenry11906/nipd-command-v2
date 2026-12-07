-- Close service-role access to obsolete uncertified legacy transfer mutation routes.
-- Preserve definitions and records for reconciliation; the newer coverage gate is unchanged.
REVOKE EXECUTE ON FUNCTION public.wf_offer_shift(uuid),public.wf_claim_shift(uuid),public.wf_decide_shift(uuid,boolean,text),public.wf_release_detail(uuid),public.wf_claim_detail(uuid),public.wf_decide_detail(uuid,boolean,text) FROM PUBLIC,anon,authenticated,service_role;
