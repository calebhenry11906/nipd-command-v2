(()=>{
"use strict";
const $=id=>document.getElementById(id);
let tab="Directory";
function mount(){
 const old=navigate,anchor=$("module");if(!anchor)return;
 anchor.insertAdjacentHTML("afterend",'<section class="ed-root" id="directoryRoot"></section>');
 navigate=function(id){if(id==="directory"){old(id);$("module").classList.remove("active");$("directoryRoot").classList.add("active");$("title").textContent="Employee Directory";$("subtitle").textContent="Protected personnel profiles";shell()}else{$("directoryRoot").classList.remove("active");old(id)}};
}
function shell(){
 tab="Directory";const el=$("directoryRoot");el.innerHTML='<div class="ed-heading"><div><small>PERSONNEL MANAGEMENT</small><h2>Employee Directory</h2><p>Protected department roster, command structure, and separate testing workflows.</p></div></div><div class="ed-tabs" role="tablist">'+["Directory","Attendance","My Timesheets","Timesheet Approvals","Personnel Administration"].map(x=>'<button type="button" data-ed-tab="'+x+'">'+x+'</button>').join("")+'</div><div class="ed-content" id="edContent"></div><details class="ed-disclaimer"><summary>Privacy and access restrictions</summary><p>The Employee Directory is retrieved from protected Supabase records after authentication. Restricted personnel details are requested separately and checked on the server. Attendance and timesheet prototype controls are disabled; use protected Shift Assignment for work-hour records.</p></details><div class="ed-overlay" id="edOverlay" hidden role="dialog" aria-modal="true"></div>';
 el.querySelectorAll("[data-ed-tab]").forEach(b=>b.onclick=()=>{tab=b.dataset.edTab;render()});render();
}
function render(){
 $("directoryRoot").querySelectorAll("[data-ed-tab]").forEach(b=>{const on=b.dataset.edTab===tab;b.classList.toggle("active",on);b.setAttribute("aria-selected",String(on))});
 const content=$("edContent");content.replaceChildren();if(tab!=="Directory"){const p=document.createElement("p");p.textContent=tab==="Personnel Administration"?"Use the protected Administration module if authorized.":tab==="Attendance"?"Protected attendance is not certified.":"Use Shift Assignment for protected work-hour reports and time entry.";content.append(p)}
}

mount();
})();
