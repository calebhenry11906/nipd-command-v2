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
document.head.append(style);
let selected=localDay(),view="Monthly",shift="Alpha",records=null,authorized=false,request=0,notice="Sign in through Workforce Staging to access staffing records.";
function el(tag,value,cls){const n=document.createElement(tag);if(value!==undefined)n.textContent=value;if(cls)n.className=cls;return n}
function button(label,action){const b=el("button",label);b.type="button";b.onclick=action;return b}
function draw(){
 panel.replaceChildren(el("h3","Shift Staffing Board"),el("p","New Iberia Police Department · Workforce Staging"),el("p",notice,"sb-note"));
 const tools=el("div",undefined,"sb-tools");
 const picker=el("select");picker.setAttribute("aria-label","Patrol shift");
 for(const s of SHIFTS){const o=el("option",s);o.value=s;o.selected=s===shift;picker.append(o)}
 picker.onchange=()=>{shift=picker.value;draw()};
 const mode=el("select");mode.setAttribute("aria-label","Calendar view");
 for(const v of ["Daily","Weekly","Monthly"]){const o=el("option",v);o.value=v;o.selected=v===view;mode.append(o)}
 mode.onchange=()=>{view=mode.value;draw()};
 const date=el("input");date.type="date";date.value=selected;date.setAttribute("aria-label","Selected date");date.onchange=()=>{if(date.value){selected=date.value;draw()}};
 tools.append(picker,mode,button("Previous",()=>{selected=move(selected,view,-1);draw()}),date,button("Next",()=>{selected=move(selected,view,1);draw()}),button("Today",()=>{selected=localDay();draw()}),button("Refresh",refresh));
 const print=button("Print / Save PDF",()=>{if(!authorized)return;document.body.classList.add("sb-print");try{window.print()}finally{document.body.classList.remove("sb-print")}});print.disabled=!authorized;tools.append(print);
 panel.append(tools,el("h4",shift+" Shift · "+view+" · "+selected));
 if(!authorized){panel.append(el("p","Protected staffing data is locked. No roster or shortage estimates are shown.","sb-state"));renderCoverage(panel,{shift,date:selected});return}
 panel.append(el("p","NOT CERTIFIED — readiness records only. Do not use for staffing decisions. Missing records are not off-duty dates or zero staffing.","sb-state"));
 const grid=el("div",undefined,"sb-grid");if(view==="Daily")grid.style.gridTemplateColumns="1fr";
 if(view==="Monthly"){const start=new Date(range(selected,view)[0]+"T12:00:00Z");for(let i=0;i<(start.getUTCDay()+6)%7;i++){const blank=el("div");blank.setAttribute("aria-hidden","true");grid.append(blank)}}
 for(const day of range(selected,view)){
  const card=el("article",undefined,"sb-day");const title=button(new Date(day+"T12:00:00Z").toLocaleDateString("en-US",{timeZone:"UTC",weekday:"short",month:"short",day:"numeric"}),()=>{selected=day;view="Daily";draw()});card.append(title);
  const matches=rosterFor(records,shift,day);card.append(el("p",staffingStatus(matches),"sb-state"));
  for(const r of matches){card.append(el("p","Assigned records: "+(r.assigned_active??"—")+" / "+(r.required??"—")),el("p","Lieutenant records: "+(r.lieutenant_count??"—")+" · Sergeant records: "+(r.sergeant_count??"—")),el("p","Confirmed availability: Unknown"));if(r.invalid_assignments)card.append(el("p","Invalid assignments require review"))}
  grid.append(card);
 }
 panel.append(grid,el("p","Generated "+new Date().toLocaleString("en-US",{timeZone:"America/Chicago"})+" CT · Read-only staging report","sb-note"));renderCoverage(panel,{shift,date:selected});
}
async function refresh(){
 const token=++request;authorized=false;records=null;notice="Checking protected staffing access…";draw();
 try{
 const {data:{user},error}=await db.auth.getUser();if(token!==request)return;if(error||!user)throw Error("auth");
 const assurance=await db.auth.mfa.getAuthenticatorAssuranceLevel();if(token!==request)return;if(assurance.error||assurance.data?.currentLevel!=="aal2")throw Error("mfa");
 const result=await db.rpc("wf_staffing_readiness",{p_agency:agency});if(token!==request)return;
 if(result.error||!Array.isArray(result.data?.shifts))throw Error("rpc");
 records=result.data;authorized=true;notice="Authenticated readiness data loaded. Operational staffing calculation is not connected.";
 }catch{if(token!==request)return;notice="Staffing records unavailable. Verify staging sign-in, authenticator and server permissions."}
 draw();
}
const prev=window.navigate;
if(typeof prev==="function")window.navigate=function(id){prev(id);if(id==="schedule"){if(root&&!root.contains(panel))root.append(panel);refresh()}else{++request;authorized=false;records=null;panel.replaceChildren()}};
db.auth.onAuthStateChange(()=>{++request;authorized=false;records=null;notice="Session changed. Refresh to verify access.";if(root?.classList.contains("active")){draw();setTimeout(()=>{if(root.classList.contains("active"))refresh()},0)}});
