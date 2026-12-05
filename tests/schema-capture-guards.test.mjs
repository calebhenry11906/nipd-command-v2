import test from "node:test";
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {tmpdir} from "node:os";
const script=fileURLToPath(new URL("../scripts/capture-staging-schema.sh",import.meta.url));
const root=fileURLToPath(new URL("../",import.meta.url));
const run=(overrides={},out=tmpdir())=>spawnSync("bash",[script,out],{encoding:"utf8",env:{PATH:process.env.PATH,PGHOST:"db.qvnldjidqyuwglksdtlm.supabase.co",PGDATABASE:"postgres",PGPORT:"5432",PGSSLMODE:"verify-full",PGUSER:"fictional",...overrides}});
test("capture script syntax",()=>assert.equal(spawnSync("bash",["-n",script]).status,0));
test("capture refuses production and implicit database hosts",()=>{
 for(const PGHOST of ["db.czdrsblgwmovhoznlxvm.supabase.co","", "localhost"]){
  const r=run({PGHOST});assert.notEqual(r.status,0);assert.match(r.stderr,/Refusing non-staging/);
 }
});
test("capture refuses connection override and insecure SSL",()=>{
 for(const extra of [{PGHOSTADDR:"127.0.0.1"},{PGSERVICE:"other"},{PGSERVICEFILE:"other"}]){
  const r=run(extra);assert.notEqual(r.status,0);assert.match(r.stderr,/Connection overrides/);
 }
 const r=run({PGSSLMODE:"disable"});assert.notEqual(r.status,0);assert.match(r.stderr,/Require PGSSLMODE/);
});
test("capture refuses writing to repository",()=>{
 const r=run({},root);assert.notEqual(r.status,0);assert.match(r.stderr,/Never export schema into the Git checkout/);
});
