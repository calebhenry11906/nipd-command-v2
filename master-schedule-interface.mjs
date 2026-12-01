import {allowedActions,validMember,validReason} from "./master-schedule-core.mjs";
function el(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=String(text);return n}
function option(n,value,label){const o=el("option",label);o.value=value;n.append(o)}
function form(root,title,action){const f=el("form"),fs=el("fieldset");f.append(fs);fs.append(el("legend",title));root.append(f);return {f,fs,field(label,tag="input",type){const l=el("label",label),n=el(tag);if(type)n.type=type;l.append(n);fs.append(l);return n},submit(label,fn){const b=el("button",label);b.type="submit";fs.append(b);f.onsubmit=e=>{e.preventDefault();fn(b)}}}}
function table(root,heads,rows){const wrap=el("div");wrap.className="master-table-wrap";const t=el("table"),h=el("thead"),tr=el("tr");for(const x of heads){const th=el("th",x);th.scope="col";tr.append(th)}h.append(tr);t.append(h);const body=el("tbody");for(const row of rows){const r=el("tr");for(const x of row)r.append(el("td",x));body.append(r)}t.append(body);wrap.append(t);root.append(wrap)}
const ct=t=>Number.isFinite(Date.parse(t))?new Date(t).toLocaleString("en-US",{timeZone:"America/Chicago",hourCycle:"h23"}):"Unknown";
export function renderMaster(root,{options,data,history,notice,onCreate,onRead,onMember,onTransition,onPrint}){
 if(!options)return;
 const section=el("section");section.id="masterSchedule";section.className="time-entry-panel master-schedule";
 section.append(el("h3","Command · Master Schedule"),el("p","STAGING PLANNING ONLY — not an operational roster. Publication does not activate assignments or coverage."));if(notice)section.append(el("p",notice));
 const create=form(section,"Create master version");
 const draft=create.field("Rotation draft","select");option(draft,"","Choose draft");for(const d of options.drafts)option(draft,d.id,d.start+" – "+d.end+" (exclusive)");draft.required=true;
 const prior=create.field("Prior version (optional history link)","select");option(prior,"","None");for(const v of options.versions)option(prior,v.id,v.start+" · "+v.state+" · "+v.id.slice(0,8));
 const reason=create.field("Reason","textarea");reason.required=true;reason.minLength=4;reason.maxLength=500;create.submit("Create planning version",b=>{if(!draft.value||!validReason(reason.value))return;b.disabled=true;onCreate(draft.value,prior.value||null,reason.value.trim())});
 const pick=el("select");pick.setAttribute("aria-label","Master schedule version");option(pick,"","Select version");for(const v of options.versions)option(pick,v.id,v.start+" – "+v.end+" · "+v.state+" · "+v.id.slice(0,8));if(data)pick.value=data.version.id;pick.onchange=()=>onRead(pick.value);section.append(pick);
 if(!data){section.append(el("p","Select an authorized version to review."));root.append(section);return}
 const v=data.version,s=data.snapshot;const name=id=>options.employees.find(e=>e.id===id)?.name??"Historical employee "+String(id).slice(0,8);
 section.append(el("h4","Version "+v.id.slice(0,8)+" · "+v.state),el("p",v.starts_on+" to "+v.ends_before+" (exclusive) · Anchor "+v.anchor),el("p","Alpha week 1: "+(v.alpha_week1?"short":"opposite")+" · Bravo week 1: "+(v.bravo_week1?"short":"opposite")+" · Eight-week swap: "+(v.swap_eight_weeks?"yes":"no")),el("p","Prior version: "+(v.prior_id??"None")),el("p","Conflicts: "+s.overlaps+" assignment overlaps · "+s.detail_conflicts+" security detail conflicts · "+s.acting_unverified+" unverified acting proposals"),el("p","Projected patrol hours only; overtime and operational completeness are not certified."));
 const print=el("button","Print / Save planning schedule");print.type="button";print.className="master-control";print.onclick=onPrint;section.append(print);
 if(v.state==="draft"&&v.created_by===options.actor){
 const edit=form(section,"Effective-dated assignment");const employee=edit.field("Employee","select");option(employee,"","Choose employee");for(const e of options.employees)option(employee,e.id,e.name+" · "+e.rank);employee.required=true;
 const shift=edit.field("Shift","select");for(const x of ["Alpha","Bravo","Charlie","Delta"])option(shift,x,x);
 const from=edit.field("Effective from","input","date"),to=edit.field("Effective until (exclusive)","input","date");for(const x of [from,to]){x.required=true;x.min=v.starts_on;x.max=v.ends_before}from.value=v.starts_on;to.value=v.ends_before;
 const kind=edit.field("Assignment type","select");for(const x of ["regular","temporary","acting"])option(kind,x,x);
 const role=edit.field("Duty role","select");for(const x of ["patrol","Lieutenant","Sergeant"])option(role,x,x);
 const why=edit.field("Administrative reason","textarea");why.required=true;why.minLength=4;why.maxLength=500;
 edit.fs.append(el("p","Acting proposals block approval until separate authority certification exists."));
 edit.submit("Save draft assignment",b=>{const x={employee:employee.value,shift:shift.value,from:from.value,to:to.value,kind:kind.value,role:role.value,reason:why.value.trim()};if(!validMember(x,v)){why.setCustomValidity("Check dates, role and reason");why.reportValidity();why.setCustomValidity("");return}b.disabled=true;onMember(v.id,x)});
 }
 const actions=allowedActions(v,options.actor,s);
 if(actions.length){const review=form(section,"Independent command review");const action=review.field("Action","select");for(const a of actions)option(action,a,a==="publish"?"Publish planning snapshot only":a);const why=review.field("Decision reason","textarea");why.required=true;why.minLength=4;why.maxLength=500;review.submit("Record decision",b=>{if(!validReason(why.value))return;if(action.value==="publish"&&!window.confirm("Publish this staging planning snapshot? Operational activation remains locked."))return;b.disabled=true;onTransition(v.id,action.value,why.value.trim())})}
 section.append(el("h4","Projected employee patrol hours"));table(section,["Employee","Projected hours"],s.employees.map(e=>[name(e.employee_id),e.projected_patrol_hours]));
 section.append(el("h4","Generated assignments"));table(section,["Date","Shift","Employee","Role","Type","Start CT","End CT"],s.assignments.map(a=>[a.work_date,a.shift_name,name(a.employee_id),a.duty_role,a.kind,ct(a.begins_at),ct(a.ends_at)]));
 const hist=el("div");hist.className="master-control";hist.append(el("h4","Version audit history"));if(!history)hist.append(el("p","History unavailable."));else{for(const a of history){const d=el("details");d.append(el("summary",ct(a.at)+" · "+a.action),el("pre",JSON.stringify(a.changes??{},null,2)));hist.append(d)}if(!history.length)hist.append(el("p","No events returned."))}section.append(hist);
 root.append(section);
}
