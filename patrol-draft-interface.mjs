import {validDraft} from "./patrol-draft-core.mjs";
function el(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n}
export function renderPatrolDraft(root,{options,draft,notice,onCreate,onRead,onCall}){
 if(!options)return;
 const section=el("section");section.className="time-entry-panel";section.append(el("h3","Command · Patrol schedule drafts"),el("p","Uncertified planning only. No operational assignments, alerts or coverage are activated. Confirm rotation anchor and phases before use."));
 if(notice)section.append(el("p",notice));
 const form=el("form"),fields=el("fieldset");form.append(fields);
 function field(label,tag,type){const l=el("label",label),n=el(tag);if(type)n.type=type;l.append(n);fields.append(l);return n}
 const anchor=field("Confirmed Monday rotation anchor","input","date"),from=field("First date","input","date"),to=field("End date (exclusive, maximum 56 days)","input","date");
 for(const n of [anchor,from,to])n.required=true;
 function phase(label){const n=field(label,"select");for(const [v,t] of [["","Select verified pattern"],["true","Off Mon/Tue, work Wed/Thu"],["false","Opposite pattern"]]){const o=el("option",t);o.value=v;n.append(o)}n.required=true;return n}
 const a=phase("Alpha anchor week"),b=phase("Bravo anchor week"),swap=field("Swap day/night after every eight weeks (explicit choice)","select");
 for(const [v,t] of [["","Select verified rule"],["true","Swap"],["false","Do not swap"]]){const o=el("option",t);o.value=v;swap.append(o)}swap.required=true;
 const create=el("button","Generate draft");create.type="submit";fields.append(create);
 form.onsubmit=e=>{e.preventDefault();if(!a.value||!b.value||!swap.value)return;const v={anchor:anchor.value,from:from.value,to:to.value,alpha:a.value==="true",bravo:b.value==="true",swap:swap.value==="true"};if(!validDraft(v)){to.setCustomValidity("Check Monday anchor and date range");to.reportValidity();to.setCustomValidity("");return}create.disabled=true;onCreate(v)};section.append(form);
 const chooser=el("select");chooser.setAttribute("aria-label","Saved schedule draft");const placeholder=el("option","Select saved draft");placeholder.value="";chooser.append(placeholder);
 for(const d of options.drafts){const o=el("option",d.start+" to "+d.end+" · anchor "+d.anchor);o.value=d.id;chooser.append(o)}if(draft)chooser.value=draft.draft;chooser.onchange=()=>{if(chooser.value)onRead(chooser.value)};section.append(chooser);
 if(draft){
 const table=el("table"),head=el("tr");for(const x of ["Date","Shift","Central time","Minimum available","Required","Coverage hours"])head.append(el("th",x));table.append(head);
 const fmt=t=>new Date(t).toLocaleString("en-US",{timeZone:"America/Chicago",hourCycle:"h23",month:"short",day:"numeric",hour:"2-digit",minute:"2-digit"});
 for(const r of draft.shifts){const tr=el("tr");for(const x of [r.date,r.shift,fmt(r.start)+" – "+fmt(r.end),r.diagnostics?.minimum_available??"Unknown",r.required,r.diagnostics?.coverage_hours??"Unknown"])tr.append(el("td",String(x)));table.append(tr)}section.append(table);
 section.append(el("h4","Draft on-call assignments"));for(const r of draft.on_call)section.append(el("p",r.date+" · "+r.employee));
 const f=el("form"),day=el("input"),employee=el("select");day.type="date";day.required=true;day.setAttribute("aria-label","On-call date");employee.setAttribute("aria-label","On-call employee");
 for(const m of options.employees){const o=el("option",m.name+" · "+m.shift);o.value=m.id;employee.append(o)}
 const save=el("button","Set draft on-call");save.type="submit";save.disabled=!options.employees.length;f.append(day,employee,save);f.onsubmit=e=>{e.preventDefault();save.disabled=true;onCall(draft.draft,day.value,employee.value)};section.append(f);
 }
 root.append(section);
}
