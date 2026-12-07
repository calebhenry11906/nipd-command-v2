import {CATEGORIES,hourStatus} from "./overtime-report-core.mjs";
function el(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n}
export function renderOvertime(root,{data,day,selected,onSelect,onDay,onAck,onPrint}){
 const panel=el("section");panel.className="ot-report";panel.id="overtimeReport";
 panel.append(el("h3","Overtime & Work Hours"),el("p","Workforce Staging · Uncertified diagnostic report. Missing work records are not zero hours. Not payroll certified."));
 const tools=el("div");tools.className="sb-tools";const date=el("input");date.type="date";date.value=day;date.setAttribute("aria-label","14-day period starting date");date.onchange=()=>{if(date.value)onDay(date.value)};tools.append(date);
 const pick=el("select");pick.setAttribute("aria-label","Employee report");for(const r of data?.employees??[]){const o=el("option",r.employee+" · "+r.rank);o.value=r.employee_id;pick.append(o)};if(data?.employees.some(r=>r.employee_id===selected))pick.value=selected;pick.onchange=()=>onSelect(pick.value);tools.append(pick);
 const row=data?.employees.find(r=>r.employee_id===pick.value);
 const print=el("button","Print employee report");print.type="button";print.disabled=!row;print.onclick=()=>onPrint(panel);tools.append(print);panel.append(tools);
 if(!row){panel.append(el("p","No authorized report available."));root.append(panel);return}
 const m=row.metrics;panel.append(el("h4",row.employee+" · "+row.rank),el("p",new Date(data.start).toLocaleDateString("en-US",{timeZone:"America/Chicago"})+" to "+new Date(Date.parse(data.end)-1).toLocaleDateString("en-US",{timeZone:"America/Chicago"})+" CT (14 calendar days)"),el("p",hourStatus(m)),el("p","Recorded actual: "+m.worked_hours.toFixed(2)+" h | Projected: "+m.projected_hours.toFixed(2)+" h | Longest continuous: "+m.continuous_hours.toFixed(2)+" h"));
 const table=el("table");for(const [key,label] of Object.entries(CATEGORIES)){const tr=el("tr"),th=el("th",label),td=el("td",typeof m.categories?.[key]==="number"?m.categories[key].toFixed(2)+" h":"No recorded intervals");th.scope="row";tr.append(th,td);table.append(tr)}panel.append(table,el("p","Categories may overlap; projected total uses the union of work intervals. Scheduled patrol is not proof of worked time."),el("p","Generated "+new Date().toLocaleString("en-US",{timeZone:"America/Chicago"})+" CT · Workforce Staging · Not payroll certified."));
 if(m.warning){const ack=el("div");ack.className="sb-tools";const reason=el("textarea");reason.placeholder="Supervisor acknowledgment reason";reason.maxLength=500;const b=el("button","Acknowledge warning");b.type="button";b.onclick=()=>{if(reason.value.trim().length>=4)onAck(row.employee_id,reason.value.trim());else reason.reportValidity()};reason.required=true;reason.minLength=4;ack.append(reason,b);panel.append(el("p","Acknowledgments recorded: "+row.acknowledgments.length+" (historical; does not waive restrictions)."),ack)}
 root.append(panel);
}

/* Print only the selected, already authorized report. No new window, persistence or network. */
export function printEmployeeReport(panel){
 if(!panel?.isConnected||document.hidden||panel.querySelector("button")?.disabled)return false;
 if(document.getElementById("workHoursPrintCopy"))return false;
 const copy=panel.cloneNode(true);copy.id="workHoursPrintCopy";
 copy.querySelectorAll(".sb-tools,button,input,select,textarea").forEach(n=>n.remove());
 const style=document.createElement("style");
 style.textContent=`#workHoursPrintCopy{display:none}@media print{
 @page{size:letter portrait;margin:12mm}
 body.work-hours-print> :not(#workHoursPrintCopy){display:none!important}
 body.work-hours-print{display:block!important;margin:0!important;padding:0!important;background:white!important;color:black!important;height:auto!important;overflow:visible!important}
 body.work-hours-print>#workHoursPrintCopy{display:block!important;position:static!important;width:auto!important;margin:0!important;padding:0!important;border:0!important;background:white!important;color:black!important;font:11pt Arial,sans-serif}
 #workHoursPrintCopy table{width:100%;border-collapse:collapse}
 #workHoursPrintCopy th,#workHoursPrintCopy td{color:black!important;border-bottom:1px solid #999;padding:6pt;text-align:left}
 #workHoursPrintCopy tr{break-inside:avoid}
 }`;
 document.head.append(style);document.body.append(copy);document.body.classList.add("work-hours-print");
 try{window.print();return true}finally{copy.remove();style.remove();document.body.classList.remove("work-hours-print")}
}
