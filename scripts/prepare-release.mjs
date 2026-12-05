// Offline packaging only. No network, deployment, database mutations or secrets.
import {readFileSync,writeFileSync,mkdirSync,existsSync,realpathSync} from "node:fs";
import {resolve,dirname,relative,sep} from "node:path";
import {fileURLToPath} from "node:url";
export const ROOT=fileURLToPath(new URL("../",import.meta.url));
const PROJECT="qvnldjidqyuwglksdtlm";
const STAGING_AGENCY="0364257b-f54f-40cb-a34a-0cb125afb16d";
const PRODUCTION_PROJECT="czdrsblgwmovhoznlxvm";
const PUBLIC_FILES=Object.freeze([
"index.html","leave-secure.html","assets/nipd-shield.svg",
"shift-assignments.css","leave-training.css","equipment.css","security-details.css","employee-directory.css","design-foundation.css",
"policies-directives.js","phase4-policy-library.js","daily-links.js","dashboard-identity.js","shift-assignments.js","leave-training.js","employee-directory.js","phase2b-leave.js","phase2c-roster.js","phase3b-directory.js","phase3b-profiles.js","phase3b-admin.js","request-list-renderer.js","admin-details-renderer.js","my-requests-center.js","admin-center.js","admin-access-gate.js","admin-bulk-import.js",
"universal-auth-core.mjs","staffing-board-core.mjs","staffing-calculation-engine.mjs","staffing-staging-adapter.mjs","coverage-request-core.mjs","coverage-request-interface.mjs","overtime-report-core.mjs","overtime-report-interface.mjs","time-entry-core.mjs","time-entry-interface.mjs","patrol-draft-core.mjs","patrol-draft-interface.mjs","master-schedule-core.mjs","master-schedule-interface.mjs"]);
const CLIENT_FILES=new Set(["leave-secure.html","phase4-policy-library.js","dashboard-identity.js","phase2b-leave.js","phase2c-roster.js","phase3b-directory.js","phase3b-profiles.js","phase3b-admin.js","admin-access-gate.js","admin-bulk-import.js"]);
const STAGING_URL="https://"+PROJECT+".supabase.co";
export function validateConfig(config){
 if(config.target!=="staging")throw Error("Production packaging remains locked pending explicit release authorization");
 if(config.supabaseUrl!==STAGING_URL)throw Error("Wrong database target");
 if(!/^sb_publishable_[A-Za-z0-9_-]+$/.test(config.publishableKey))throw Error("Only a publishable key is permitted");
 if(config.agencyId!==STAGING_AGENCY)throw Error("Wrong staging agency");
 return Object.freeze({...config});
}
export function prepareRelease({root=ROOT,out,target="staging"}={}){
 if(target!=="staging")throw Error("Production packaging remains locked pending explicit release authorization");
 if(!out)throw Error("A new output directory is required");
 root=realpathSync(root);out=resolve(out);
 if(out===root||root.startsWith(out+sep)||existsSync(out))throw Error("Output must be a new directory; refusing overwrite");
 const login=readFileSync(resolve(root,"leave-secure.html"),"utf8");
 const match=login.match(/createClient\("https:\/\/qvnldjidqyuwglksdtlm\.supabase\.co","(sb_publishable_[A-Za-z0-9_-]+)"/);
 if(!match)throw Error("Staging login config changed; review source");
 const cfg=validateConfig({target,supabaseUrl:STAGING_URL,publishableKey:match[1],agencyId:STAGING_AGENCY});
 const data=new Map();
 for(const name of PUBLIC_FILES){
  const source=readFileSync(resolve(root,name),"utf8");
  if(source.includes(PRODUCTION_PROJECT)||/sb_secret_[A-Za-z0-9_-]+/.test(source))throw Error("Production reference or secret in "+name);
  let s=source;
  if(CLIENT_FILES.has(name)){
   const importLine='import {RELEASE_CONFIG} from "./release-config.mjs";\n';
   const pair=JSON.stringify(STAGING_URL)+","+JSON.stringify(cfg.publishableKey);
   if(!s.includes(pair))throw Error("Client configuration drift: "+name);
   s=s.replaceAll(pair,"RELEASE_CONFIG.supabaseUrl,RELEASE_CONFIG.publishableKey");
   s=s.replaceAll(JSON.stringify(cfg.publishableKey),"RELEASE_CONFIG.publishableKey");
   s=s.replaceAll(JSON.stringify(STAGING_AGENCY),"RELEASE_CONFIG.agencyId");
   s=s.replaceAll(JSON.stringify(STAGING_URL+"/functions/v1/nipd-bulk-accounts"),'RELEASE_CONFIG.supabaseUrl+"/functions/v1/nipd-bulk-accounts"');
   if(name.endsWith(".html"))s=s.replace('<script type="module">','<script type="module">\n'+importLine);
   else s=importLine+s;
  }
  if(s.includes(PROJECT)||s.includes(cfg.publishableKey)||s.includes(STAGING_AGENCY)||/sb_publishable_[A-Za-z0-9_-]+/.test(s))throw Error("Uncentralized connection setting in "+name);
  data.set(name,s);
 }
 data.set("release-config.mjs","// Generated staging-only configuration; no secret credentials.\nexport const RELEASE_CONFIG=Object.freeze("+JSON.stringify(cfg)+");\n");
 // Every relative HTML entry point and ES module import must be present in the allowlist.
 for(const [name,s] of data){
  if(!/\.(html|js|mjs)$/.test(name))continue;
  const links=[...s.matchAll(/(?:src|href)=["']([^"'#]+\.(?:html|js|mjs|css|svg)(?:\?[^"']*)?)["']/g)].map(x=>x[1]);
  const imports=[...s.matchAll(/\bfrom\s+["'](\.\/[^"']+)["']/g)].map(x=>x[1]);
  for(const link of [...links,...imports]){
   if(/^https?:/.test(link))continue;
   const key=relative(root,resolve(root,dirname(name),link.split("?")[0])).split(sep).join("/");
   if(!data.has(key))throw Error("Missing allowlisted dependency "+key+" in "+name);
  }
 }
 mkdirSync(out,{recursive:false});
 for(const [name,s] of data){const path=resolve(out,name);mkdirSync(dirname(path),{recursive:true});writeFileSync(path,s,{flag:"wx"});}
 return {target,files:data.size,output:out,productionLocked:true};
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const target=process.argv[2]||"staging";
 console.log(JSON.stringify(prepareRelease({target,out:process.argv[3]||resolve(ROOT,"release-candidate")})));
}
