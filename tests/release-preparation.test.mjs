import test from "node:test";
import assert from "node:assert/strict";
import {mkdtempSync,readFileSync,readdirSync,existsSync,rmSync} from "node:fs";
import {tmpdir} from "node:os";
import {join} from "node:path";
import {prepareRelease,validateConfig} from "../scripts/prepare-release.mjs";
test("allowlisted candidate excludes old login, test data, migration scripts and secrets",()=>{
 const parent=mkdtempSync(join(tmpdir(),"nipd-release-"));const out=join(parent,"candidate");
 try{
  const report=prepareRelease({out});
  assert.equal(report.target,"staging");assert.equal(report.productionLocked,true);
  for(const p of ["secure.html","sql","supabase","tests","docs",".github","equipment.js","security-details.js","ftep-access.js","directory-command.js","timesheets.js"])assert.equal(existsSync(join(out,p)),false,p);
  const cfg=readFileSync(join(out,"release-config.mjs"),"utf8");
  assert.match(cfg,/qvnldjidqyuwglksdtlm/);assert.doesNotMatch(cfg,/czdrsblgwmovhoznlxvm|sb_secret_/);
  for(const name of readdirSync(out).filter(x=>/\.(html|js|mjs)$/.test(x)&&x!=="release-config.mjs")){
   const body=readFileSync(join(out,name),"utf8");assert.doesNotMatch(body,/qvnldjidqyuwglksdtlm|czdrsblgwmovhoznlxvm|sb_publishable_|sb_secret_/);
  }
  assert.match(readFileSync(join(out,"leave-secure.html"),"utf8"),/createClient\(RELEASE_CONFIG\.supabaseUrl,RELEASE_CONFIG\.publishableKey/);
  assert.throws(()=>prepareRelease({out}),/refusing overwrite/);
 }finally{rmSync(parent,{recursive:true,force:true})}
});
test("production packaging is explicitly locked",()=>{
 assert.throws(()=>prepareRelease({target:"production",out:join(tmpdir(),"not-created")}),/Production packaging remains locked/);
 assert.throws(()=>validateConfig({target:"production"}),/Production packaging remains locked/);
});
test("staging config rejects other project, wrong agency and secret keys",()=>{
 const base={target:"staging",supabaseUrl:"https://qvnldjidqyuwglksdtlm.supabase.co",publishableKey:"sb_publishable_test",agencyId:"0364257b-f54f-40cb-a34a-0cb125afb16d"};
 assert.equal(validateConfig(base).target,"staging");
 assert.throws(()=>validateConfig({...base,supabaseUrl:"https://example.invalid"}),/Wrong database target/);
 assert.throws(()=>validateConfig({...base,agencyId:"wrong"}),/Wrong staging agency/);
 assert.throws(()=>validateConfig({...base,publishableKey:"sb_secret_test"}),/Only a publishable key/);
});
