import test from "node:test";
import assert from "node:assert/strict";
import {totp,config,denied,BASE} from "./staging-real-auth.mjs";
test("RFC 6238 TOTP vector reduced to six digits",()=>assert.equal(totp("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ",59000),"287082"));
test("missing configuration fails closed",()=>assert.throws(()=>config({})));
test("nonpublishable keys rejected",()=>assert.throws(()=>config({NIPD_STAGING_CONFIRM:"fictional-only",NIPD_STAGING_PUBLISHABLE_KEY:"sb_secret_test"})));
test("staging destination pinned",()=>assert.equal(BASE,"https://qvnldjidqyuwglksdtlm.supabase.co"));
test("denial is not a network or server failure",()=>{assert.ok(denied({status:403,body:{code:"42501"}}));assert.equal(denied({status:500}),false);assert.equal(denied({status:404}),false)});
