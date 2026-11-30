// NIPD Command v2 — authoritative staging shift workspace.
// Live data comes only from protected AAL2 Supabase RPCs.
// No browser-only roster is used for staffing decisions.
import {createClient} from "https://esm.sh/@supabase/supabase-js@2.108.0";
const db=createClient("https://qvnldjidqyuwglksdtlm.supabase.co","sb_publishable_LovOph-C6UpNNq1oNR4TQQ_1VYEiChB");
const AGENCY="0364257b-f54f-40cb-a34a-0cb125afb16d";
const root=document.getElementById("assignmentRoot");
const tabs=[["rotation","Two-Week Rotation"],["directory","Personnel & Units"],["schedule","Dated Shift Coverage"],["requests","Coverage Requests"]];
const restrictedKeys=new Set(["home_address","emergency_name","emergency_phone","emergency_relationship","emergency_address","personal_phone"]);
let currentTab="rotation",search="",unit="All",requestSeq=0,cache=null;
const rotation=window.NIPD_ROTATION_PLANNER;
let rotationAnchor="2026-11-30",rotationStart="2026-11-30",rotationDay="2026-11-30";
let coverageDate="",coverageShift="All";
const chicagoDay=(value)=>{
 const d=new Date(value);
 if(!Number.isFinite(d.getTime()))return "";
 const parts=new Intl.DateTimeFormat("en-US",{timeZone:"America/Chicago",year:"numeric",month:"2-digit",day:"2-digit"}).formatToParts(d);
 const get=type=>parts.find(p=>p.type===type)?.value||"";
 return [get("year"),get("month"),get("day")].join("-");
};
const validDay=value=>/^\d{4}-\d{2}-\d{2}$/.test(value);
const element=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!==undefined)n.textContent=String(txt);if(cls)n.className=cls;return n};
const date=value=>{const d=new Date(value);return Number.isFinite(d.getTime())?d.toLocaleString("en-US",{month:"short",day:"numeric",year:"numeric",hour:"numeric",minute:"2-digit",timeZone:"America/Chicago"}):"Unknown date"};
const button=(label,callback,cls="")=>{const b=element("button",label,cls);b.type="button";b.onclick=callback;return b};
function empty(host,message){host.replaceChildren(element("p",message,"as-empty"))}
function alertMessage(message,kind="notice"){const p=element("p",message,"as-alert as-"+kind);return p}
function toolbar(){
 const wrap=element("div",undefined,"as-heading");
 const heading=element("div");heading.append(element("h2","Shift Assignments"),element("p","Protected personnel roster and dated staffing · Staging only"));
 wrap.append(heading,button("Refresh",refresh,"as-refresh"));return wrap;
}
function shell(){
 if(!root)return;
 root.replaceChildren();
 root.classList.add("as-integrated");
 root.append(toolbar(),alertMessage("The directory, dated shifts and coverage queues are sourced from protected Supabase records. Dated staffing remains uncertified, and shortage emails are disabled.","warning"));
 const switcher=element("nav",undefined,"as-tabs");switcher.setAttribute("aria-label","Shift assignment sections");
 for(const [id,label] of tabs){const b=button(label,()=>{currentTab=id;render();},"as-tab");b.dataset.asTab=id;switcher.append(b)}
 root.append(switcher);
 const box=element("section",undefined,"as-content");box.id="asContent";root.append(box);
}
function render(){
 const box=document.getElementById("asContent");if(!box||!root?.classList.contains("active"))return;
 for(const b of root.querySelectorAll("[data-as-tab]")){b.classList.toggle("selected",b.dataset.asTab===currentTab);b.setAttribute("aria-current",String(b.dataset.asTab===currentTab))}
 if(!cache){empty(box,"Loading authorized staging records…");return}
 if(currentTab==="rotation")renderRotation(box);
 else if(currentTab==="directory")renderDirectory(box);
 else if(currentTab==="schedule")renderDated(box);
 else renderCoverage(box);
}
function safeDirectory(entries){
 if(!Array.isArray(entries))throw Error("Personnel directory response was not a list.");
 return entries.filter(p=>p&&p.id&&typeof p.name==="string").map(p=>{
   const copy={};
   for(const key of ["id","name","rank","rcn","division","unit","supervisor_name","supervisor_person_id","is_demo","assignments"])if(Object.prototype.hasOwnProperty.call(p,key))copy[key]=p[key];
   if([...restrictedKeys].some(k=>Object.prototype.hasOwnProperty.call(p,k)))throw Error("Unexpected restricted information in directory response.");
   return copy;
 });
}
function demoEditor(person){
 const form=element("form",undefined,"as-demo-editor");
 const unitInput=element("input");unitInput.type="text";unitInput.name="unit";unitInput.value=person.unit||"";unitInput.maxLength=72;unitInput.required=true;unitInput.setAttribute("aria-label","New fictional unit");
 const reason=element("input");reason.type="text";reason.maxLength=400;reason.minLength=8;reason.required=true;reason.placeholder="Reason (at least 8 characters)";reason.setAttribute("aria-label","Reason for fictional unit change");
 const submit=element("button","Save fictional unit","as-refresh");submit.type="submit";
 const status=element("p",undefined,"as-editor-status");status.setAttribute("role","status");
 form.append(element("p","Fictional staging primary unit only; saved to Supabase and audited. This does not assign a dated shift.","as-description"),unitInput,reason,submit,status);
 form.onsubmit=async event=>{
  event.preventDefault();submit.disabled=true;status.textContent="Saving authorized fictional change…";
  try{
   const {data,error}=await db.rpc("wf_roster_update_demo_unit",{p_agency:AGENCY,p_person:person.id,p_unit:unitInput.value.trim(),p_reason:reason.value.trim()});
   if(error)throw Error("Authorization or validation rejected this change. No edit was saved.");
   if(data?.updated!==true)throw Error("Update was not confirmed by Supabase.");
   status.textContent="Saved and audited. Reloading protected roster…";
   await refresh();
  }catch(e){status.textContent=e.message;submit.disabled=false}
 };
 return form;
}
function renderDirectory(box){
 box.replaceChildren(element("h3","Personnel & Unit Assignments"));
 box.append(element("p","Live authorized employee directory. This view does not use local-storage edits, and does not certify deployable shift staffing.","as-description"));
 const head=element("div",undefined,"as-filters");
 const input=element("input");input.type="search";input.placeholder="Search employee, rank, unit, radio number";input.setAttribute("aria-label","Search personnel");input.value=search;
 input.oninput=e=>{
  search=e.target.value;const cursor=e.target.selectionStart;
  renderDirectory(box);const next=box.querySelector('input[type="search"]');
  if(next){next.focus();try{next.setSelectionRange(cursor,cursor)}catch{}}
 };
 const units=["All",...new Set(cache.people.map(p=>p.unit||"Unassigned").sort())];
 const select=element("select");select.setAttribute("aria-label","Filter personnel by unit");
 for(const u of units){const opt=element("option",u);opt.value=u;select.append(opt)}
 if(units.includes(unit))select.value=unit;else{unit="All";select.value="All"}
 select.onchange=e=>{unit=e.target.value;renderDirectory(box)};
 head.append(input,select);box.append(head);
 const filtered=cache.people.filter(p=>(unit==="All"||(p.unit||"Unassigned")===unit)&&[p.name,p.rank,p.unit,p.rcn,p.division].join(" ").toLowerCase().includes(search.toLowerCase()));
 const counts=element("p",filtered.length+" of "+cache.people.length+" active directory records","as-count");box.append(counts);
 const groups=element("div",undefined,"as-groups");
 const names=[...new Set(filtered.map(p=>p.unit||"Unassigned"))].sort();
 for(const name of names){
 const rows=filtered.filter(p=>(p.unit||"Unassigned")===name);
 const panel=element("article",undefined,"as-card");
 const top=element("div",undefined,"as-card-head");top.append(element("h4",name),element("span",rows.length+" listed","as-chip"));panel.append(top);
 for(const person of rows){
 const row=element("details",undefined,"as-person");
 const summary=element("summary",person.name+" · "+(person.rank||"Unspecified rank")+(person.rcn?" · RCN "+person.rcn:""));
 const d=element("div",undefined,"as-person-details");
 const add=(label,val)=>{const p=element("p");p.append(element("strong",label+": "),document.createTextNode(val||"Not listed"));d.append(p)};
 add("Division",person.division);add("Unit",person.unit);add("Supervisor",person.supervisor_name);add("Assignments",Array.isArray(person.assignments)?person.assignments.join(", "):"");
 if(person.is_demo)d.append(element("small","Fictional staging record"));
 if(person.is_demo&&cache.canDemoEdit)d.append(demoEditor(person));
 row.append(summary,d);panel.append(row);
 }
 groups.append(panel);
 }
 if(!groups.children.length)groups.append(element("p","No personnel match your search.","as-empty"));
 box.append(groups);
}
function renderRotation(box){
 box.replaceChildren(element("h3","Alpha · Bravo · Charlie · Delta — Rotation Planner"));
 box.append(alertMessage("PLANNING PREVIEW ONLY: Rotations are calculated from the selected reference Monday, not certified assignments. Leave, training, shift swaps, overtime, absences and relief have NOT been reconciled. No staffing alerts or shift assignments are created.","warning"));
 if(!rotation){box.append(alertMessage("Rotation calculation module unavailable.","warning"));return}
 const controls=element("div",undefined,"as-rotation-controls");
 const startLabel=element("label");startLabel.append(element("span","Display week beginning (Monday)"));
 const start=element("input");start.type="date";start.value=rotationStart;start.setAttribute("aria-label","Display Monday for two-week rotation");
 start.onchange=()=>{
  const m=rotation.monday(start.value);
  if(m){rotationStart=m;rotationDay=m;renderRotation(box)}
 };
 startLabel.append(start);
 const anchorLabel=element("label");anchorLabel.append(element("span","Reference Monday: first week OFF Mon/Tue for Alpha and Bravo"));
 const ref=element("input");ref.type="date";ref.value=rotationAnchor;ref.setAttribute("aria-label","Rotation phase reference Monday");
 ref.onchange=()=>{
  const m=rotation.monday(ref.value);
  if(m){rotationAnchor=m;renderRotation(box)}
 };
 anchorLabel.append(ref);
 const back=button("Previous 2 weeks",()=>{rotationStart=rotation.addDays(rotationStart,-14);rotationDay=rotationStart;renderRotation(box)},"as-refresh");
 const forward=button("Next 2 weeks",()=>{rotationStart=rotation.addDays(rotationStart,14);rotationDay=rotationStart;renderRotation(box)},"as-refresh");
 controls.append(startLabel,anchorLabel,back,forward);box.append(controls);
 box.append(element("p","Reference phase is editable and is NOT yet an approved department rotation anchor. Dates use Louisiana local calendar days. Night shifts end the following morning.","as-description"));
 const tableWrap=element("div",undefined,"as-rotation-scroll");
 const table=element("table",undefined,"as-rotation-table");
 const header=element("thead");
 const hr=element("tr");
 for(const label of ["Date","Alpha · Days","Bravo · Nights","Charlie · Days","Delta · Nights"]){hr.append(element("th",label))}
 header.append(hr);table.append(header);
 const body=element("tbody");
 for(const r of rotation.rows(rotationStart,rotationAnchor)){
  const tr=element("tr");
  if(r.date===rotationDay)tr.classList.add("as-rotation-selected");
  const day=element("td");
  const pick=button(r.day.slice(0,3)+" "+r.date,()=>{rotationDay=r.date;renderRotation(box)},"as-date-pick");
  pick.setAttribute("aria-pressed",String(r.date===rotationDay));day.append(pick);tr.append(day);
  for(const shift of r.shifts){
   const td=element("td");
   const state=element("span",shift.working?"Scheduled pattern":"Off pattern",shift.working?"as-pattern-on":"as-pattern-off");
   td.append(state);tr.append(td);
  }
  body.append(tr);
 }
 table.append(body);tableWrap.append(table);box.append(tableWrap);
 const detail=element("section",undefined,"as-rotation-detail");
 detail.append(element("h4","Rotation detail · "+rotationDay));
 const entries=rotation.shifts;
 const groups=element("div",undefined,"as-rotation-groups");
 for(const shift of entries){
  const isOn=rotation.isWorking(rotationDay,rotationAnchor,shift.group);
  const card=element("article",undefined,"as-rotation-card");
  card.append(element("h5",shift.name+" · "+shift.period),element("strong",isOn?"Work pattern":"Off pattern"));
  if(isOn){
   // Directory-unit listing is not a roster assignment, and never proves deployable staffing.
   const members=cache.people.filter(p=>(p.unit||"").trim().toLowerCase()===shift.name.toLowerCase());
   const line=members.length?members.map(p=>p.name).join(", "):"No matching unit records in the protected directory.";
   card.append(element("p","Directory unit members ("+members.length+"): "+line,"as-description"));
   card.append(element("p","Minimum planned shift staffing: 5 (1 Lieutenant, 1 Sergeant, 3 Officers). Actual availability and shortages: NOT VERIFIED.","as-description"));
  }else card.append(element("p","Off-pattern does not exclude approved overtime, on-call work or special assignments.","as-description"));
  groups.append(card);
 }
 detail.append(groups);
 const leaveBox=element("section",undefined,"as-rotation-leave");
 leaveBox.append(element("h5","Approved leave and training · Authorized records"));
 if(!cache.leaveAvailable){
  leaveBox.append(element("p","Approved leave records unavailable or access was denied. Coverage status remains unknown.","as-description"));
 }else{
  const overlaps=cache.approvedLeave.filter(item=>{
   const a=chicagoDay(item.start),b=chicagoDay(item.end);
   return a&&b&&a<=rotationDay&&rotationDay<=b;
  });
  if(!overlaps.length)leaveBox.append(element("p","No matching authorized approved records returned for this date. This is NOT confirmation that everyone is available.","as-description"));
  else{
   for(const item of overlaps){
    const row=element("p",undefined,"as-leave-row");
    const kind=typeof item.kind==="string"?item.kind:"Leave / training";
    const name=typeof item.employee==="string"?item.employee:"Authorized employee";
    row.textContent=name+" · "+kind+" · "+date(item.start)+" – "+date(item.end);
    leaveBox.append(row);
   }
   leaveBox.append(element("p","Calendar-date overlap only; this does not establish which shift hours are affected. Verify approved absences and identity matching before certifying coverage.","as-description"));
  }
 }
 detail.append(leaveBox,element("p","An employee's unit listing does not establish that they are assigned or available on this date. Approved leave, actual timekeeping and transfers must be reconciled before showing shortages.","as-description"));
 box.append(detail);
}
function renderDated(box){
 box.replaceChildren(element("h3","Dated Shift Coverage"));
 box.append(element("p","Review recorded shifts by date and shift. Staffing counts remain provisional until authorized certification reconciles leave, relief, and supervisor assignments.","as-description"));
 const s=cache.staff;
 if(!s){box.append(alertMessage("Staffing readiness could not be retrieved. No staffing figures will be shown.","warning"));return}
 const certified=s.authoritative===true&&s.alerts_enabled===true;
 box.append(alertMessage(certified?"Readiness data is available":"Not Certified — Alerts Disabled","warning"));
 if(s.reason)box.append(element("p",s.reason,"as-description"));
 const shifts=Array.isArray(s.shifts)?s.shifts.filter(x=>x&&typeof x.shift_name==="string"&&x.start):[];
 const filters=element("div",undefined,"as-filters as-coverage-filters");
 const dateLabel=element("label");dateLabel.append(element("span","Coverage date"));
 const dateInput=element("input");dateInput.type="date";dateInput.value=validDay(coverageDate)?coverageDate:"";dateInput.setAttribute("aria-label","Filter dated coverage by date");
 dateInput.onchange=()=>{coverageDate=dateInput.value;renderDated(box)};
 dateLabel.append(dateInput);
 const shiftLabel=element("label");shiftLabel.append(element("span","Shift"));
 const select=element("select");select.setAttribute("aria-label","Filter dated coverage by shift");
 const names=["All",...new Set(shifts.map(x=>x.shift_name))].sort((a,b)=>a==="All"?-1:b==="All"?1:a.localeCompare(b));
 for(const name of names){const opt=element("option",name==="All"?"All shifts":name);opt.value=name;select.append(opt)}
 if(!names.includes(coverageShift))coverageShift="All";
 select.value=coverageShift;select.onchange=()=>{coverageShift=select.value;renderDated(box)};
 shiftLabel.append(select);
 const clear=button("Clear filters",()=>{coverageDate="";coverageShift="All";renderDated(box)},"as-refresh");
 filters.append(dateLabel,shiftLabel,clear);box.append(filters);
 const shown=shifts.filter(x=>(!coverageDate||chicagoDay(x.start)===coverageDate)&&(coverageShift==="All"||x.shift_name===coverageShift))
  .sort((a,b)=>new Date(a.start)-new Date(b.start)||a.shift_name.localeCompare(b.shift_name));
 const summary=element("div",undefined,"as-coverage-summary");
 const field=(name,value)=>{const item=element("div",undefined,"as-summary-item");item.append(element("strong",value),element("span",name));summary.append(item)};
 field("Recorded shifts",shown.length);
 field("Assigned records",shown.reduce((n,x)=>n+(Number(x.assigned_active)||0),0));
 field("Required positions",shown.reduce((n,x)=>n+(Number(x.required)||0),0));
 field("Invalid assignments",shown.reduce((n,x)=>n+(Number(x.invalid_assignments)||0),0));
 box.append(summary);
 box.append(element("p","Counts above summarize recorded assignments only—not verified available officers, available overtime slots, or certified shortages.","as-description"));
 const grid=element("div",undefined,"as-groups");
 for(const shift of shown){
  const panel=element("article",undefined,"as-card");
  const hd=element("div",undefined,"as-card-head");hd.append(element("h4",shift.shift_name+" · "+date(shift.start)),element("span","Not Certified","as-chip"));panel.append(hd);
  const dl=element("dl",undefined,"as-metrics");
  for(const [label,value] of [["Active records",shift.assigned_active],["Required",shift.required],["Lieutenants",shift.lieutenant_count],["Sergeants",shift.sergeant_count],["Invalid",shift.invalid_assignments]]){
   const item=element("div");item.append(element("dt",label),element("dd",value??0));dl.append(item)}
  panel.append(dl,element("p","Recorded shift "+date(shift.start)+" – "+date(shift.end)+"; no shortage notifications.","as-description"));grid.append(panel);
 }
 if(!grid.children.length)grid.append(element("p",shifts.length?"No dated shifts match these filters. Try another date or clear the filters.":"No dated shift records are configured.","as-empty"));
 box.append(grid);
}
function renderCoverage(box){
 box.replaceChildren(element("h3","Coverage & Transfers"));
 box.append(element("p","Existing protected requests are shown for review. Uncertified shortage records are not pickup opportunities, and new shortage requests are blocked until roster certification.","as-description"));
 const c=cache.coverage;
 if(!c){box.append(alertMessage("Unable to load the authorized coverage board.","warning"));return}
 const board=cache.shiftBoard;
 if(board){
  const shiftAreas=[
   ["Available shift releases",board.available_shifts],
   ["My scheduled assignments",board.my_assignments],
   ["Supervisor transfer approvals",board.approvals]
  ];
  for(const [label,items] of shiftAreas){
    const panel=element("section",undefined,"as-card");panel.append(element("h4",label));
    if(!Array.isArray(items)||!items.length)panel.append(element("p","No records available.","as-empty"));
    else for(const item of items){
      const row=element("div",undefined,"as-request");
      const summary=[item.shift,item.start?date(item.start):null,item.status].filter(Boolean).join(" · ");
      row.append(element("strong",summary||"Shift assignment"),element("small","Current authenticated database record"));
      panel.append(row);
    }
    box.append(panel);
  }
 } else box.append(alertMessage("Shift transfer board could not be loaded.","warning"));
 const rows=[
 ["Certified shortage opportunities",cache.staff?.authoritative===true&&cache.staff?.alerts_enabled===true?c.vacancies:[]],
 ["My coverage requests",c.mine],
 ["Assigned supervisor review",c.review]
 ];
 for(const [label,list] of rows){
 const panel=element("section",undefined,"as-card");panel.append(element("h4",label));
 if(!Array.isArray(list)||!list.length)panel.append(element("p",label==="Certified shortage opportunities"?"Unavailable until the authorized staffing roster is certified.":"No requests available.","as-empty"));
 else for(const request of list){
   const row=element("div",undefined,"as-request");
   const summary=[request.shift,request.employee,request.status,request.start?date(request.start):null].filter(Boolean).join(" · ");
   row.append(element("strong",summary||"Coverage request"),element("small","Review status only · Protected workflow"));
   panel.append(row);
 }
 box.append(panel);
 }
}
async function refresh(){
 const ticket=++requestSeq;
 cache=null;
 shell();render();
 try{
  const {data:{user},error}=await db.auth.getUser();
  if(ticket!==requestSeq)return;
  if(error||!user){cache=null;empty(document.getElementById("asContent"),"Authorized staging sign-in required. Sign in and complete MFA before viewing the personnel roster.");return}
  const assurance=await db.auth.mfa.getAuthenticatorAssuranceLevel();
  if(assurance.error||assurance.data.currentLevel!=="aal2")throw Error("Authenticator verification is required.");
  const results=await Promise.all([
    db.rpc("wf_directory_list",{p_agency:AGENCY}),
    db.rpc("wf_staffing_readiness",{p_agency:AGENCY}),
    db.rpc("wf_coverage_board",{p_agency:AGENCY}),
    db.rpc("wf_my_agencies"),
    db.rpc("wf_board",{p_agency:AGENCY}),
    db.rpc("wf_leave_overview",{p_agency:AGENCY})
  ]);
  if(ticket!==requestSeq)return;
  if(results[0].error)throw Error("Authenticated personnel directory is unavailable.");
  const roles=results[3].error?[]:Array.isArray(results[3].data)?results[3].data:[];
  const actorRole=roles.find(x=>x.id===AGENCY)?.rank;
  const leaveAvailable=!results[5].error&&Array.isArray(results[5].data?.approved_calendar);
  const approvedLeave=leaveAvailable?results[5].data.approved_calendar.filter(r=>r&&r.start&&r.end).map(r=>({start:r.start,end:r.end,kind:r.kind,employee:r.employee})):[];
  cache={people:safeDirectory(results[0].data),staff:results[1].error?null:results[1].data,coverage:results[2].error?null:results[2].data,shiftBoard:results[4].error?null:results[4].data,approvedLeave,leaveAvailable,canDemoEdit:["Lieutenant","Captain","Chief"].includes(actorRole)};
  render();
 }catch(err){
  if(ticket!==requestSeq)return;
  cache=null;const box=document.getElementById("asContent");
  if(box)box.replaceChildren(alertMessage(err.message||"Protected roster unavailable.","warning"));
 }
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){
 previous(id);
 if(id==="schedule"){document.getElementById("module")?.classList.remove("active");root?.classList.add("active");currentTab="rotation";refresh()}
 else {++requestSeq;root?.classList.remove("active")}
};
db.auth.onAuthStateChange(()=>{if(root?.classList.contains("active"))refresh()});
