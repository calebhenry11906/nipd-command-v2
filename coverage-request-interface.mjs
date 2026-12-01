// Interface shell only. No operational records, permissions or mutations until
// a protected, server-authorized coverage API is integrated and verified.
export const COVERAGE_TABS=["Request Coverage","Available Coverage","Pending Approvals","My Coverage","Coverage History"];
const descriptions={
 "Request Coverage":"Publish full or partial shift coverage after server authorization.",
 "Available Coverage":"Eligible opportunities will appear after protected retrieval.",
 "Pending Approvals":"Releasing and receiving supervisors will review assigned requests.",
 "My Coverage":"Your submissions and confirmed assignments will appear here.",
 "Coverage History":"Authorized staffing decisions and audit events will appear here."
};
function element(tag,text){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n}
export function renderCoverage(root,{shift,date,selected="Request Coverage",data=null,onSelect=()=>{}}={}){
 const section=element("section");section.className="coverage-interface";section.setAttribute("aria-label","Coverage requests");
 section.append(element("h4","Staffing Coverage"),element("p","Read-only staging — publishing, volunteering and approvals are locked."));
 const nav=element("div");nav.className="sb-tools";nav.setAttribute("role","group");nav.setAttribute("aria-label","Coverage views");
 const body=element("div");body.setAttribute("aria-live","polite");
 function show(tab){
  onSelect(tab);
  for(const b of nav.children)b.setAttribute("aria-pressed",String(b.textContent===tab));
  body.replaceChildren(element("h5",tab),element("p",descriptions[tab]));
  if(tab==="Request Coverage"){
   const form=element("form");form.className="coverage-form";
   form.addEventListener("submit",e=>e.preventDefault());
   const fieldset=element("fieldset");fieldset.disabled=true;
   function field(label,control){const l=element("label",label);l.append(control);fieldset.append(l)}
   function select(values,current){const n=element("select");for(const v of values){const o=element("option",v);o.value=v;o.selected=v===current;n.append(o)}return n}
   function input(type,value){const n=element("input");n.type=type;if(value!==undefined)n.value=value;return n}
   field("Receiving shift",select(["Alpha","Bravo","Charlie","Delta"],shift));
   field("Start date (Central time)",input("date",date));
   field("Start time",input("time"));field("End date (Central time)",input("date"));field("End time",input("time"));
   field("Required qualification",select(["Patrol","Lieutenant","Sergeant"],"Patrol"));
   const count=input("number","1");count.min="1";count.max="50";field("Personnel needed",count);
   field("Operational reason",element("textarea"));
   const publish=element("button","Publish coverage request");publish.type="submit";publish.disabled=true;fieldset.append(publish);form.append(fieldset);body.append(form);
  }else{
   const rows=tab==="My Coverage"?data?.mine:tab==="Pending Approvals"?data?.review:tab==="Coverage History"?data?.mine?.filter(r=>["confirmed","denied","withdrawn","canceled"].includes(r.status)):data?.available;
   if(!Array.isArray(rows))body.append(element("p","Records unavailable — not a confirmed empty list."));
   else if(!rows.length)body.append(element("p",tab==="Available Coverage"?"Opportunity discovery is locked.":"No matching records returned."));
   else for(const r of rows){const item=element("article");item.className="sb-day";const fmt=x=>Number.isFinite(Date.parse(x))?new Date(x).toLocaleString("en-US",{timeZone:"America/Chicago"}):"Unknown";item.append(element("h6",String(r.shift??"Shift")+" · "+String(r.status??"Unknown")),element("p",fmt(r.start)+" – "+fmt(r.end)+" CT"),element("p","Qualification: "+String(r.role??"Unknown")));if(tab==="Pending Approvals")item.append(element("p","Employee: "+String(r.employee??"Unknown")));body.append(item);}
   if(tab==="Coverage History")body.append(element("p","Personal completed requests only; department audit history is not connected."));
   const action=element("button",tab==="Available Coverage"?"Volunteer":tab==="Pending Approvals"?"Review decision":tab==="My Coverage"?"Withdraw pending request":"View audit record");action.type="button";action.disabled=true;body.append(action);
  }
 }
 for(const tab of COVERAGE_TABS){const b=element("button",tab);b.type="button";b.onclick=()=>show(tab);nav.append(b)}
 section.append(nav,body);root.append(section);show(COVERAGE_TABS.includes(selected)?selected:COVERAGE_TABS[0]);
}
