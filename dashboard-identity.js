import {createClient} from "https://esm.sh/@supabase/supabase-js@2.108.0";
const db=createClient("https://qvnldjidqyuwglksdtlm.supabase.co","sb_publishable_LovOph-C6UpNNq1oNR4TQQ_1VYEiChB");
const agency="0364257b-f54f-40cb-a34a-0cb125afb16d";
let sequence=0;
const dashboard=document.getElementById("dashboard");
const active=()=>!document.hidden&&dashboard?.classList.contains("active");
const pendingStates=new Set(["supervisor","final","pending","releasing","receiving","requested","open","available","pickup_requested","awaiting_releasing_supervisor","awaiting_receiving_supervisor","returned"]);
function updateHeading(title){
 window.NIPD_DASHBOARD_TITLE=title;
 const current=document.getElementById("title");
 if(current&&dashboard?.classList.contains("active"))current.textContent=title;
}
function clear(){
 ++sequence;updateHeading("Department Dashboard");
 const count=document.getElementById("pendingCount"),records=document.getElementById("records");
 if(count)count.textContent="—";
 if(records){const p=document.createElement("p");p.textContent="Open My Requests for your protected request history.";records.replaceChildren(p)}
}
async function loadIdentity(){
 clear();if(!active())return;
 const ticket=sequence,current=()=>ticket===sequence&&active();
 try{
  const {data:{user},error}=await db.auth.getUser();
  if(!current()||error||!user)return;
  const assurance=await db.auth.mfa.getAuthenticatorAssuranceLevel();
  if(!current()||assurance.error||assurance.data?.currentLevel!=="aal2")return;
  const [identity,requests]=await Promise.allSettled([db.rpc("wf_dashboard_identity",{p_agency:agency}),db.rpc("wf_my_requests_summary",{p_agency:agency})]);
  if(!current())return;
  if(identity.status==="fulfilled"&&!identity.value.error){
   const v=identity.value.data,rank=typeof v?.rank==="string"?v.rank.trim():"",last=typeof v?.last_name==="string"?v.last_name.trim():"";
   if(rank&&last)updateHeading(rank+" "+last+(last.endsWith("s")?"'":"'s")+" Dashboard");
  }
  if(requests.status!=="fulfilled"||requests.value.error)return;
  const items=requests.value.data;
   const ids=new Set();
  const timestamp=value=>typeof value==="string"&&/^\d{4}-\d{2}-\d{2}T.*(?:Z|[+-]\d{2}:\d{2})$/i.test(value)&&Number.isFinite(Date.parse(value));
  if(!Array.isArray(items)||!items.every(x=>{
   if(!x||!["id","kind","source","status"].every(k=>typeof x[k]==="string"&&x[k].trim().length>0)||!timestamp(x.created_at)||!timestamp(x.updated_at)||Date.parse(x.updated_at)<Date.parse(x.created_at))return false;
   const key=JSON.stringify([x.source,x.kind,x.id]);if(ids.has(key))return false;
   ids.add(key);return true;
  }))return;
  const count=document.getElementById("pendingCount"),records=document.getElementById("records");
  if(count)count.textContent=String(items.filter(x=>pendingStates.has(x.status)).length);
  if(records){
   const p=document.createElement("p");p.textContent=items.length?"Your latest recorded requests · staging":"No recorded requests for this account.";
   const list=document.createElement("ul");
   for(const r of [...items].sort((a,b)=>Date.parse(b.updated_at)-Date.parse(a.updated_at)).slice(0,5)){
    const li=document.createElement("li");li.textContent=r.kind+" · "+r.status.replaceAll("_"," ");list.append(li);
   }
   records.replaceChildren(p,list);
  }
 }catch(_){if(current())clear()}
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){previous(id);if(active())loadIdentity();else clear()};
db.auth.onAuthStateChange(()=>{clear();if(active())setTimeout(loadIdentity,0)});
document.addEventListener("visibilitychange",()=>{clear();if(active())loadIdentity()});
window.addEventListener("pagehide",clear);
window.addEventListener("pageshow",event=>{if(event.persisted){clear();if(active())loadIdentity()}});
loadIdentity();
