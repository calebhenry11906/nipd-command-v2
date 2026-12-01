import {masterOptions,masterPayload,masterHistory} from "./master-schedule-core.mjs";
import {renderMaster} from "./master-schedule-interface.mjs";
import {draftOptions,draftPayload} from "./patrol-draft-core.mjs";
import {renderPatrolDraft} from "./patrol-draft-interface.mjs";
import {timeEntryPayload} from "./time-entry-core.mjs";
import {renderTimeEntry} from "./time-entry-interface.mjs";
import {workBounds,workPayload} from "./overtime-report-core.mjs";
import {renderOvertime} from "./overtime-report-interface.mjs";
import {reportBounds,staffingPayload,coveragePayload,intervalLines} from "./staffing-staging-adapter.mjs";
import {renderCoverage} from "./coverage-request-interface.mjs";
import {SHIFTS,localDay,range,move,rosterFor,staffingStatus} from "./staffing-board-core.mjs";
import {createClient} from "https://esm.sh/@supabase/supabase-js@2.108.0";
const db=createClient("https://qvnldjidqyuwglksdtlm.supabase.co","sb_publishable_LovOph-C6UpNNq1oNR4TQQ_1VYEiChB");
const agency="0364257b-f54f-40cb-a34a-0cb125afb16d";
const root=document.getElementById("assignmentRoot");
const panel=document.createElement("section");panel.id="phase2cRoster";panel.className="assign-panel";panel.style.marginTop="18px";

panel.classList.add("staffing-board");
const style=document.createElement("style");
style.textContent=`
.staffing-board{padding:1rem;border:1px solid #64748b;border-radius:12px}
.sb-tools{display:flex;flex-wrap:wrap;gap:.5rem;align-items:center;margin:1rem 0}
.sb-tools button,.sb-tools select,.sb-tools input{min-height:44px;padding:.5rem;color:inherit;background:transparent;border:1px solid #64748b;border-radius:8px}
.sb-grid{display:grid;grid-template-columns:repeat(7,minmax(0,1fr));gap:.5rem}
.sb-day{border:1px solid #64748b;border-radius:8px;padding:.65rem;min-width:0;overflow-wrap:anywhere}
.sb-day button{color:inherit;background:transparent;border:0;text-decoration:underline;cursor:pointer;padding:.3rem}
.coverage-interface{margin-top:1rem;padding:1rem;border:1px solid #64748b;border-radius:10px}
.coverage-form fieldset{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:.8rem;border:0;padding:0}
.coverage-form label{display:grid;gap:.35rem}
.coverage-form input,.coverage-form select,.coverage-form textarea{min-height:44px;width:100%;box-sizing:border-box}
.coverage-interface button[aria-pressed=true]{outline:2px solid currentColor}
@media print{.coverage-interface{display:none!important}}
.sb-state{font-weight:700;color:#a16207}.sb-note{font-size:.85rem}
@media(max-width:740px){.sb-grid{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media print{@page{size:letter landscape;margin:10mm}body.sb-print *{visibility:hidden!important}body.sb-print #phase2cRoster,body.sb-print #phase2cRoster *{visibility:visible!important}body.sb-print #phase2cRoster{position:absolute;left:0;top:0;width:100%;background:white;color:black;box-sizing:border-box}body.sb-print .sb-tools{display:none!important}body.sb-print .sb-grid{grid-template-columns:repeat(7,minmax(0,1fr))}body.sb-print .sb-day{break-inside:avoid}body.sb-print .sb-state{color:black}}
`;
style.textContent += `
.ot-report{margin-top:1rem;padding:1rem;border:1px solid #64748b;border-radius:10px}
.ot-report table{width:100%;border-collapse:collapse}.ot-report th,.ot-report td{text-align:left;padding:.5rem;border-bottom:1px solid #64748b}
@media print{body.sb-print .ot-report{display:none!important}body.ot-print *{visibility:hidden!important}body.ot-print #overtimeReport,body.ot-print #overtimeReport *{visibility:visible!important}body.ot-print #overtimeReport{position:absolute;left:0;top:0;width:100%;background:white;color:black;box-sizing:border-box}body.ot-print #overtimeReport .sb-tools{display:none!important}}
`;
style.textContent += `.time-entry-panel{margin-top:1rem;padding:1rem;border:1px solid #64748b;border-radius:10px}.time-entry-panel fieldset{display:grid;gap:.6rem;border:0}.time-entry-panel label{display:grid;gap:.3rem}.time-entry-panel input,.time-entry-panel select,.time-entry-panel textarea{min-height:44px;max-width:100%}@media print{.time-entry-panel{display:none!important}}`;
style.textContent += `.master-table-wrap{overflow-x:auto}.master-schedule table{width:100%;border-collapse:collapse}.master-schedule td,.master-schedule th{padding:.4rem;text-align:left;border-bottom:1px solid #64748b}.master-schedule pre{white-space:pre-wrap;overflow-wrap:anywhere}@media print{body.master-print *{visibility:hidden!important}body.master-print #masterSchedule,body.master-print #masterSchedule *{visibility:visible!important}body.master-print #masterSchedule{display:block!important;position:absolute;left:0;top:0;width:100%;background:white;color:black}body.master-print #masterSchedule form,body.master-print #masterSchedule select,body.master-print .master-control{display:none!important}body.master-print .master-table-wrap{overflow:visible}body.master-print tr{break-inside:avoid}}`;
document.head.append(style);
let masterOpts=null,masterData=null,masterEvents=null,masterId="",masterNotice="",masterBusy=false;
let scheduleOptions=null,scheduleDraft=null,scheduleNotice="",scheduleId="";
let timeEntries=null,timeNotice="";
let overtime=null,otDay=localDay(),otEmployee="",otNotice="";
let active=false,coverage=null,coverageTab="Request Coverage",poll=null;
let selected=localDay(),view="Monthly",shift="Alpha",records=null,authorized=false,request=0,notice="Sign in through Workforce Staging to access staffing records.";
function el(tag,value,cls){const n=document.createElement(tag);if(value!==undefined)n.textContent=value;if(cls)n.className=cls;return n}
function button(label,action){const b=el("button",label);b.type="button";b.onclick=action;return b}
function drawOvertime(){
 renderOvertime(panel,{data:overtime,day:otDay,selected:otEmployee,onSelect:id=>{otEmployee=id;draw()},onDay:d=>{otDay=d;refresh()},onAck:acknowledge,onPrint:()=>{if(!active||!overtime)return;document.body.classList.add("ot-print");try{window.print()}finally{document.body.classList.remove("ot-print")}}});if(otNotice)panel.append(el("p",otNotice,"sb-note"));renderTimeEntry(panel,{data:timeEntries,employees:overtime?.employees??[],notice:timeNotice,onSubmit:submitTime,onDecide:decideTime});
}
function drawSchedule(){renderPatrolDraft(panel,{options:scheduleOptions,draft:scheduleDraft,notice:scheduleNotice,onCreate:createSchedule,onRead:readSchedule,onCall:setOnCall});renderMaster(panel,{options:masterOpts,data:masterData,history:masterEvents,notice:masterNotice,onCreate:createMaster,onRead:readMaster,onMember:editMaster,onTransition:transitionMaster,onPrint:()=>{if(!active||!masterData)return;document.body.classList.add("master-print");try{window.print()}finally{document.body.classList.remove("master-print")}}})}
function draw(){
 panel.replaceChildren(el("h3","Shift Staffing Board"),el("p","New Iberia Police Department · Workforce Staging"),el("p",notice,"sb-note"));
 const tools=el("div",undefined,"sb-tools");
 const picker=el("select");picker.setAttribute("aria-label","Patrol shift");
 for(const s of SHIFTS){const o=el("option",s);o.value=s;o.selected=s===shift;picker.append(o)}
 picker.onchange=()=>{shift=picker.value;refresh()};
 const mode=el("select");mode.setAttribute("aria-label","Calendar view");
 for(const v of ["Daily","Weekly","Monthly"]){const o=el("option",v);o.value=v;o.selected=v===view;mode.append(o)}
 mode.onchange=()=>{view=mode.value;refresh()};
 const date=el("input");date.type="date";date.value=selected;date.setAttribute("aria-label","Selected date");date.onchange=()=>{if(date.value){selected=date.value;refresh()}};
 tools.append(picker,mode,button("Previous",()=>{selected=move(selected,view,-1);refresh()}),date,button("Next",()=>{selected=move(selected,view,1);refresh()}),button("Today",()=>{selected=localDay();refresh()}),button("Refresh",refresh));
 const print=button("Print / Save PDF",()=>{if(!authorized)return;document.body.classList.add("sb-print");try{window.print()}finally{document.body.classList.remove("sb-print")}});print.disabled=!authorized;tools.append(print);
 panel.append(tools,el("h4",shift+" Shift · "+view+" · "+selected));
 if(!authorized){panel.append(el("p","Staffing data unavailable or outside your permissions.","sb-state"));renderCoverage(panel,{shift,date:selected,data:coverage,selected:coverageTab,onSelect:t=>{coverageTab=t}});drawOvertime();drawSchedule();return}
 panel.append(el("p","NOT CERTIFIED — diagnostic staffing estimates only. Do not use for staffing decisions. Missing records are not off-duty dates or zero staffing.","sb-state"));
 const grid=el("div",undefined,"sb-grid");if(view==="Daily")grid.style.gridTemplateColumns="1fr";
 if(view==="Monthly"){const start=new Date(range(selected,view)[0]+"T12:00:00Z");for(let i=0;i<(start.getUTCDay()+6)%7;i++){const blank=el("div");blank.setAttribute("aria-hidden","true");grid.append(blank)}}
 for(const day of range(selected,view)){
  const card=el("article",undefined,"sb-day");const title=button(new Date(day+"T12:00:00Z").toLocaleDateString("en-US",{timeZone:"UTC",weekday:"short",month:"short",day:"numeric"}),()=>{selected=day;view="Daily";refresh()});card.append(title);
  const matches=rosterFor(records,shift,day);card.append(el("p",staffingStatus(matches),"sb-state"));
  for(const r of matches){const d=r.diagnostics;card.append(el("p","Minimum available: "+(d?.minimum_available??"—")+" / "+r.required),el("p","Diagnostic coverage hours: "+(d?.coverage_hours??"—")),el("p","Qualified coverage hours: "+(d?.qualified_coverage_hours??"—")));for(const line of intervalLines(r))card.append(el("p",line,"sb-note"))}
  grid.append(card);
 }
 panel.append(grid,el("p","Generated "+new Date().toLocaleString("en-US",{timeZone:"America/Chicago"})+" CT · Read-only staging report","sb-note"));renderCoverage(panel,{shift,date:selected,data:coverage,selected:coverageTab,onSelect:t=>{coverageTab=t}});drawOvertime();drawSchedule();
}
async function refresh(){
 if(!active)return;
 const token=++request;authorized=false;records=null;coverage=null;overtime=null;timeEntries=null;scheduleOptions=null;scheduleDraft=null;masterOpts=null;masterData=null;masterEvents=null;notice="Checking protected staging access…";draw();
 try{
 const {data:{user},error}=await db.auth.getUser();if(token!==request||!active)return;if(error||!user)throw Error("auth");
 const assurance=await db.auth.mfa.getAuthenticatorAssuranceLevel();if(token!==request||!active)return;if(assurance.error||assurance.data?.currentLevel!=="aal2")throw Error("mfa");
 const results=await Promise.allSettled([db.rpc("wf_staffing_calculate",{p_agency:agency,...reportBounds(selected,view)}),db.rpc("wf_coverage_read_v2",{p_agency:agency}),db.rpc("wf_work_hours_report",{p_agency:agency,...workBounds(otDay)}),db.rpc("wf_time_entry_board",{p_agency:agency,...workBounds(otDay)}),db.rpc("wf_schedule_draft_options",{p_agency:agency}),scheduleId?db.rpc("wf_schedule_read_draft",{p_agency:agency,p_draft:scheduleId}):Promise.resolve({data:null}),db.rpc("wf_master_schedule_options",{p_agency:agency}),masterId?db.rpc("wf_master_schedule_read",{p_agency:agency,p_version:masterId}):Promise.resolve({data:null}),masterId?db.rpc("wf_master_schedule_history",{p_agency:agency,p_version:masterId}):Promise.resolve({data:null})]);if(token!==request||!active)return;
 const safe=i=>results[i].status==="fulfilled"&&!results[i].value.error?results[i].value.data:null;
 records=staffingPayload(safe(0));coverage=coveragePayload(safe(1));authorized=!!records;overtime=workPayload(safe(2));timeEntries=timeEntryPayload(safe(3));scheduleOptions=draftOptions(safe(4));scheduleDraft=scheduleOptions?draftPayload(safe(5)):null;masterOpts=masterOptions(safe(6));masterData=masterOpts?masterPayload(safe(7)):null;masterEvents=masterData?masterHistory(safe(8),masterId):null;
 notice=authorized?"Protected diagnostic staffing loaded. Not certified.":coverage?"Coverage records loaded; staffing access unavailable.":"Protected records unavailable. Check staging sign-in and permissions.";
 }catch{if(token!==request||!active)return;records=null;coverage=null;overtime=null;timeEntries=null;scheduleOptions=null;scheduleDraft=null;masterOpts=null;masterData=null;masterEvents=null;authorized=false;notice="Protected records unavailable. Check staging sign-in and permissions."}
 draw();
}
async function acknowledge(employee,reason){if(!active||!overtime)return;const token=request;const bounds=workBounds(otDay);try{const r=await db.rpc("wf_work_hours_acknowledge",{p_agency:agency,p_employee:employee,...bounds,p_reason:reason});if(token!==request||!active)return;otNotice=r.error?"Acknowledgment not accepted. Verify supervisory authority and current warning.":"Acknowledgment recorded.";await refresh()}catch{if(token===request&&active){otNotice="Acknowledgment unavailable.";draw()}}}
async function timeMutation(name,args){if(!active||!timeEntries)return;const token=request;try{const r=await db.rpc(name,args);if(token!==request||!active)return;timeNotice=r.error?"Time entry action not accepted. Verify dates and current authority.":"Time entry action recorded.";await refresh()}catch{if(token===request&&active){timeNotice="Time entry action unavailable.";draw()}}}
function submitTime(v){return timeMutation("wf_time_entry_submit",{p_agency:agency,p_employee:v.employee,p_category:v.category,p_start:v.start,p_end:v.end,p_reason:v.reason,p_correction:v.correction})}
function decideTime(id,yes,reason){return timeMutation("wf_time_entry_decide",{p_request:id,p_approve:yes,p_reason:reason})}
async function scheduleAction(name,args,created=false){if(!active||!scheduleOptions)return;const token=request;try{const r=await db.rpc(name,{p_agency:agency,...args});if(token!==request||!active)return;if(r.error)scheduleNotice="Draft action denied or invalid. Check authority and schedule settings.";else{scheduleNotice="Draft action recorded.";if(created)scheduleId=r.data;}await refresh()}catch{if(token===request&&active){scheduleNotice="Draft action unavailable.";draw()}}}
function createSchedule(v){return scheduleAction("wf_schedule_create_draft",{p_anchor:v.anchor,p_from:v.from,p_to:v.to,p_alpha_week1:v.alpha,p_bravo_week1:v.bravo,p_swap:v.swap},true)}
function readSchedule(id){scheduleId=id;return refresh()}
function setOnCall(id,day,employee){return scheduleAction("wf_schedule_set_on_call",{p_draft:id,p_day:day,p_employee:employee})}
async function masterAction(name,args,created=false){if(!active||!masterOpts||masterBusy)return;masterBusy=true;const token=request;try{const r=await db.rpc(name,{p_agency:agency,...args});if(token!==request||!active)return;masterNotice=r.error?"Master schedule action denied or invalid. Check current authority and conflicts.":"Planning action recorded.";if(!r.error&&created)masterId=r.data;await refresh()}catch{if(token===request&&active){masterNotice="Planning action unavailable.";draw()}}finally{masterBusy=false}}
function createMaster(draft,prior,reason){return masterAction("wf_master_schedule_create",{p_draft:draft,p_prior:prior,p_reason:reason},true)}
function readMaster(id){masterId=id;return refresh()}
function editMaster(id,x){return masterAction("wf_master_schedule_set_member",{p_version:id,p_employee:x.employee,p_shift:x.shift,p_from:x.from,p_to:x.to,p_role:x.role,p_kind:x.kind,p_reason:x.reason})}
function transitionMaster(id,action,reason){return masterAction("wf_master_schedule_transition",{p_version:id,p_action:action,p_reason:reason})}
function clear(){++request;authorized=false;records=null;coverage=null;overtime=null;timeEntries=null;scheduleOptions=null;scheduleDraft=null;masterOpts=null;masterData=null;masterEvents=null;masterId="";masterNotice="";scheduleId="";scheduleNotice="";timeNotice="";otEmployee="";otNotice="";panel.replaceChildren()}
const prev=window.navigate;
if(typeof prev==="function")window.navigate=function(id){prev(id);active=id==="schedule";clearInterval(poll);poll=null;if(active){if(root&&!root.contains(panel))root.append(panel);refresh();poll=setInterval(()=>{if(!document.hidden)refresh()},60000)}else clear()};
db.auth.onAuthStateChange(()=>{clear();if(active){notice="Session changed. Rechecking access.";draw();setTimeout(()=>{if(active)refresh()},0)}});
document.addEventListener("visibilitychange",()=>{if(active){if(document.hidden)clear();else refresh()}});
window.addEventListener("pagehide",clear);
