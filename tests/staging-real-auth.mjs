import {workBounds} from "../overtime-report-core.mjs";
import {localDay,addDays} from "../staffing-board-core.mjs";
// Real Auth integration; only dedicated fictional accounts in isolated staging agencies.
import {createHmac} from "node:crypto";
import {pathToFileURL} from "node:url";
export const BASE="https://qvnldjidqyuwglksdtlm.supabase.co";
export function totp(secret,now=Date.now()){
 const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";let bits=0,value=0;const bytes=[];
 for(const c of secret.toUpperCase().replace(/=+$/,"")){const n=alphabet.indexOf(c);if(n<0)throw Error("Invalid TOTP configuration");value=(value<<5)|n;bits+=5;if(bits>=8){bytes.push((value>>>(bits-8))&255);bits-=8}}
 const counter=Buffer.alloc(8);counter.writeBigUInt64BE(BigInt(Math.floor(now/30000)));const hash=createHmac("sha1",Buffer.from(bytes)).update(counter).digest();return String((hash.readUInt32BE(hash[19]&15)&0x7fffffff)%1000000).padStart(6,"0");
}
const uuid=x=>typeof x==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(x);
export function config(env){
 if(env.NIPD_STAGING_CONFIRM!=="fictional-only"||!env.NIPD_STAGING_PUBLISHABLE_KEY?.startsWith("sb_publishable_"))throw Error("Missing staging confirmation or publishable key");
 let f;try{f=JSON.parse(env.NIPD_AUTH_FIXTURES)}catch{throw Error("Missing fixture configuration")}
 if(!uuid(f.agency)||!uuid(f.externalAgency)||f.agency===f.externalAgency||!Array.isArray(f.accounts))throw Error("Invalid isolated agency configuration");
 const roles=["Officer","Corporal","Sergeant","Lieutenant","Captain","Chief","System Admin","External"];
 if(f.accounts.length!==roles.length||!roles.every(r=>f.accounts.filter(a=>a.role===r).length===1))throw Error("Required fictional roles missing");
 if(!f.accounts.every(a=>uuid(a.id)&&uuid(a.factorId)&&typeof a.email==="string"&&/^nipd-test-[a-z0-9-]+@example\.invalid$/.test(a.email)&&typeof a.password==="string"&&a.password.length>=12&&typeof a.totp==="string"&&/^[A-Z2-7]{16,}={0,6}$/i.test(a.totp))||new Set(f.accounts.map(a=>a.id)).size!==roles.length||new Set(f.accounts.map(a=>a.email)).size!==roles.length)throw Error("Invalid fictional credentials");
 return {key:env.NIPD_STAGING_PUBLISHABLE_KEY,...f};
}
export function denied(r){return [401,403].includes(r.status)&&(r.status===401||r.body?.code==="42501")}
async function request(key,path,token,body,method="POST"){
 const res=await fetch(BASE+path,{method,redirect:"error",signal:AbortSignal.timeout(20000),headers:{apikey:key,...(token?{Authorization:"Bearer "+token}:{}),"Content-Type":"application/json"},...(body===undefined?{}:{body:JSON.stringify(body)})});let data=null;try{data=await res.json()}catch{}return {status:res.status,body:data};
}
function ok(r){return r.status>=200&&r.status<300}
function check(condition,label){if(!condition)throw Error(label);console.log("PASS "+label)}
export async function run(env=process.env){
 const f=config(env),rpc=(token,name,args)=>request(f.key,"/rest/v1/rpc/"+name,token,args);
 const bounds=workBounds(addDays(localDay(),-1));
 const report=(token,agency)=>rpc(token,"wf_work_hours_report",{p_agency:agency,...bounds});
 const sessions=new Map();
 try{
 for(const a of f.accounts){
 const login=await request(f.key,"/auth/v1/token?grant_type=password",null,{email:a.email,password:a.password});
 check(ok(login)&&login.body?.user?.id===a.id&&typeof login.body.access_token==="string",a.role+" sign-in");
 let token=login.body.access_token;sessions.set(a.role,token);
 const own=a.role==="External"?f.externalAgency:f.agency,foreign=a.role==="External"?f.agency:f.externalAgency;
 check(denied(await report(token,own)),a.role+" AAL1 rejected");
 const challenge=await request(f.key,"/auth/v1/factors/"+a.factorId+"/challenge",token,{});
 check(ok(challenge)&&uuid(challenge.body?.id),a.role+" MFA challenge");
 const verified=await request(f.key,"/auth/v1/factors/"+a.factorId+"/verify",token,{challenge_id:challenge.body.id,code:totp(a.totp)});
 check(ok(verified)&&typeof verified.body?.access_token==="string",a.role+" MFA verified");token=verified.body.access_token;sessions.set(a.role,token);
 const user=await request(f.key,"/auth/v1/user",token,undefined,"GET");
 check(ok(user)&&user.body?.id===a.id,a.role+" signed token accepted by Auth");
 const ownReport=await report(token,own);
 check(ok(ownReport)&&ownReport.body?.employees?.some(e=>e.employee_id===a.id),a.role+" own report");
 check(denied(await report(token,foreign)),a.role+" cross-agency denial");
 const command=await rpc(token,"wf_master_schedule_options",{p_agency:own});
 check(["Captain","Chief"].includes(a.role)?ok(command)&&command.body?.activation_locked===true:denied(command),a.role+" command separation");
 const tech=await rpc(token,"wf_has_permission",{p_agency:own,p_permission:"permissions.manage",p_target_user:null});
 check(ok(tech)&&tech.body===(a.role==="System Admin"),a.role+" technical permission separation");
 }
 // Only submit and approve historical time for explicitly fictional accounts.
 const officer=f.accounts.find(a=>a.role==="Officer"),sergeant=f.accounts.find(a=>a.role==="Sergeant");
 const ot=sessions.get("Officer"),st=sessions.get("Sergeant");
 const end=new Date(Date.now()-3600000),start=new Date(end.getTime()-60000);
 const entry=await rpc(ot,"wf_time_entry_submit",{p_agency:f.agency,p_employee:officer.id,p_category:"training",p_start:start.toISOString(),p_end:end.toISOString(),p_reason:"Fictional security regression",p_correction:null});
 check(ok(entry)&&uuid(entry.body),"fictional existing request created");
 const args={p_request:entry.body,p_approve:true,p_reason:"Fictional security regression"};
 check(denied(await rpc(ot,"wf_time_entry_decide",args)),"employee self approval denied");
 check(denied(await rpc(sessions.get("External"),"wf_time_entry_decide",args)),"external approval denied");
 const decision=await rpc(st,"wf_time_entry_decide",args);check(ok(decision)&&decision.body==="approved","independent assigned supervisor approval");
 for(const a of f.accounts){
 const token=sessions.get(a.role);const logout=await request(f.key,"/auth/v1/logout?scope=local",token,{});check(ok(logout),a.role+" supported sign-out");
 check(denied(await report(token,a.role==="External"?f.externalAgency:f.agency)),a.role+" revoked token replay denied");sessions.delete(a.role);
 }
 }finally{for(const token of sessions.values()){try{await request(f.key,"/auth/v1/logout?scope=local",token,{})}catch{}}}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href)run().catch(e=>{console.error("FAIL authentication integration: "+(e instanceof Error&&/^(Missing|Invalid|Required|[A-Za-z ]+ (sign-in|rejected|challenge|verified|Auth|report|denial|separation|created|denied|approval|sign-out))$/.test(e.message)?e.message:"request or assertion failed"));process.exitCode=1});
