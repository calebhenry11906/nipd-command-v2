import {CATEGORIES} from "./overtime-report-core.mjs";
import {validateEntry} from "./time-entry-core.mjs";
function el(t,s){const n=document.createElement(t);if(s!==undefined)n.textContent=s;return n}
export function renderTimeEntry(root,{data,employees=[],onSubmit,onDecide,notice=""}){
 const section=el("section");section.className="time-entry-panel";section.append(el("h3","Employee Time Entry"),el("p","Staging only · Actual historical work, not payroll certification. Coverage remains locked."));
 if(notice)section.append(el("p",notice));
 if(!data){section.append(el("p","Protected time records unavailable."));root.append(section);return}
 const form=el("form"),fields=el("fieldset");form.append(fields);
 function field(label,n){const l=el("label",label);l.append(n);fields.append(l);return n}
 const employee=field("Employee",el("select"));const self=el("option","My own time");self.value=data.actor;employee.append(self);
 for(const r of employees.filter(r=>r.employee_id!==data.actor)){const o=el("option",r.employee);o.value=r.employee_id;employee.append(o)}
 const category=field("Category",el("select"));for(const [k,v] of Object.entries(CATEGORIES)){const o=el("option",v);o.value=k;category.append(o)}
 const start=field("Start (ISO timestamp with UTC offset, e.g. 2026-12-01T05:45:00-06:00)",el("input"));start.required=true;
 const end=field("End (ISO timestamp with UTC offset)",el("input"));end.required=true;
 const reason=field("Reason / early arrival / late departure",el("textarea"));reason.required=true;reason.minLength=4;reason.maxLength=500;
 const correction=field("Correct an approved personal entry (optional)",el("select"));const none=el("option","New entry");none.value="";correction.append(none);
 for(const r of data.mine.filter(r=>r.status==="approved")){const o=el("option",r.category+" · "+r.begins_at);o.value=r.id;correction.append(o)}
 correction.onchange=()=>{if(correction.value){employee.value=data.actor;employee.disabled=true}else employee.disabled=false};
 const submit=el("button","Submit for independent approval");submit.type="submit";fields.append(submit);
 const status=el("p");status.setAttribute("role","status");form.append(status);form.onsubmit=e=>{e.preventDefault();const v={employee:employee.value,category:category.value,start:start.value.trim(),end:end.value.trim(),reason:reason.value.trim(),correction:correction.value||null};if(!validateEntry(v)||![v.start,v.end].every(s=>/T.*(?:Z|[+-]\d\d:\d\d)$/.test(s))){status.textContent="Enter valid historical times with explicit UTC offsets and a reason.";return}submit.disabled=true;onSubmit(v)};section.append(form);
 section.append(el("h4","My submissions"));
 for(const r of data.mine)section.append(el("p",String(r.category)+" · "+String(r.begins_at)+" – "+String(r.ends_at)+" · "+String(r.status)));
 if(!data.mine.length)section.append(el("p","No personal entries returned for this period."));
 section.append(el("h4","Independent supervisor review"));
 for(const r of data.review){const item=el("article");item.className="sb-day";item.append(el("p",r.employee+" · "+r.category+" · "+r.begins_at+" – "+r.ends_at),el("p",r.reason));const why=el("textarea");why.placeholder="Decision reason";why.maxLength=500;item.append(why);for(const yes of [true,false]){const b=el("button",yes?"Approve":"Deny");b.type="button";b.onclick=()=>{if(why.value.trim().length<4){why.setCustomValidity("Enter a decision reason");why.reportValidity();why.setCustomValidity("");return}for(const x of item.querySelectorAll("button"))x.disabled=true;onDecide(r.id,yes,why.value.trim())};item.append(b)}section.append(item)}
 if(!data.review.length)section.append(el("p","No assigned independent reviews returned."));
 root.append(section);
}
