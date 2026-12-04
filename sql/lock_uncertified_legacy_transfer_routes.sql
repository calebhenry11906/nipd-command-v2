-- Staging safety lock: the newer coverage workflow is not certified.
-- Legacy mutation entry points must not bypass that lock. Preserve data, definitions,
-- and rank permission assignments. Reauthorization requires explicit certification.
revoke execute on function public.wf_offer_shift(uuid) from public, anon, authenticated;
revoke execute on function public.wf_claim_shift(uuid) from public, anon, authenticated;
revoke execute on function public.wf_decide_shift(uuid,boolean,text) from public, anon, authenticated;
-- The legacy detail claim automatically changes the assigned employee. Approval
-- requirements remain unresolved, so block both release and claim until certified.
revoke execute on function public.wf_release_detail(uuid) from public, anon, authenticated;
revoke execute on function public.wf_claim_detail(uuid) from public, anon, authenticated;
