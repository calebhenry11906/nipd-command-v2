/* Website administrator overview. Controls live in the existing access console. */
(()=>{
const module=document.getElementById("module");
const panel=document.createElement("section");panel.id="nipdAdministration";panel.className="ops-screen";panel.hidden=true;module?.append(panel);
const n=(t,x)=>{const e=document.createElement(t);if(x!==undefined)e.textContent=x;return e};
let generation=0;
function clear(){++generation;panel.replaceChildren()}
async function refresh(){
 if(window.NIPD_ADMIN_ALLOWED!==true||panel.hidden||document.hidden)return;
 const ticket=++generation;const current=()=>ticket===generation&&window.NIPD_ADMIN_ALLOWED===true&&!panel.hidden&&!document.hidden;
panel.replaceChildren(n("h2","Administration"),n("p","Verifying Website Administrator access…"));
try{
const db=window.NIPD_SECURE_CLIENT;
if(!db)throw Error("No connection");
const {data,error}=await db.rpc("wf_admin_system_overview",{p_agency:window.NIPD_SECURE_AGENCY});
if(!current())return;
if(error)throw error;
panel.replaceChildren(n("h2","System Administration"),n("p","Technical settings and authorized access. Operational approvals stay in their original modules."));
const stats=n("div");stats.className="ops-summary";
for(const [label,count] of [["Active accounts",data.active_accounts],["Website administrators",data.website_admins],["Profile delegations",data.active_edit_delegations],["Stored policy versions",data.policy_files]]){const card=n("div");card.className="ops-stat";card.append(n("strong",String(count)),n("span",label));stats.append(card)}panel.append(stats);
window.NIPD_RENDER_ADMIN_DETAILS?.(panel,data);
}catch(_){if(current())panel.replaceChildren(n("h2","Administration"),n("p","Website Administrator access is required to view system settings."))}
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){previous(id);clear();panel.hidden=id!=="settings"||window.NIPD_ADMIN_ALLOWED!==true;module?.querySelector(".ed-admin-panel")?.toggleAttribute("hidden",panel.hidden);if(!panel.hidden)refresh()};
document.addEventListener("visibilitychange",()=>{clear();if(!panel.hidden&&!document.hidden)refresh()});
window.addEventListener("pagehide",clear);
})();