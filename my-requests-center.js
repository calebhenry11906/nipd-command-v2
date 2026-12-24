/* Protected read-only request tracker; stale responses cannot cross sessions or navigation. */
(()=>{
const host=document.getElementById("module"),panel=document.createElement("section");
panel.id="nipdMyRequests";panel.className="ops-screen";panel.hidden=true;host?.append(panel);
let generation=0,subscribed=null,subscription=null;
const clear=()=>{++generation;panel.replaceChildren()};
const visible=()=>!panel.hidden&&!document.hidden;
function bind(client){
 if(subscribed===client)return !client||Boolean(subscription);
 subscription?.unsubscribe?.();subscription=null;subscribed=client;
 if(!client)return true;
 subscription=client.auth.onAuthStateChange(()=>{
  if(client!==subscribed||client!==window.NIPD_SECURE_CLIENT)return;
  clear();if(visible())setTimeout(render,0);
 })?.data?.subscription||null;
 if(!subscription||typeof subscription.unsubscribe!=="function"){subscription=null;subscribed=null;return false}
 return true;
}
async function render(){
 if(!visible())return;
 const client=window.NIPD_SECURE_CLIENT,agency=window.NIPD_SECURE_AGENCY;
 const token=++generation;
 const current=()=>token===generation&&visible()&&window.NIPD_SECURE_CLIENT===client&&window.NIPD_SECURE_AGENCY===agency;
 panel.replaceChildren();
 const title=document.createElement("h2");title.textContent="Request Tracker";
 const msg=document.createElement("p");msg.textContent="Loading your authorized submissions…";panel.append(title,msg);
 try{
  if(!bind(client)){msg.textContent="Session changes cannot be monitored. Reopen secure sign-in.";return}
  if(!client){msg.textContent="Secure data connection is unavailable.";return}
  const {data:{user},error:authError}=await client.auth.getUser();
  if(!current())return;
  if(authError||!user){msg.textContent="Sign in through Workforce Staging to view your own requests.";return}
  const assurance=await client.auth.mfa.getAuthenticatorAssuranceLevel();
  if(!current())return;
  if(assurance.error||assurance.data?.currentLevel!=="aal2"){msg.textContent="Complete multifactor verification to view your own requests.";return}
  if(!agency){msg.textContent="Secure agency context is unavailable.";return}
  const {data,error}=await client.rpc("wf_my_requests_summary",{p_agency:agency});
  if(!current())return;
  const ids=new Set();
  const timestamp=value=>typeof value==="string"&&/^\d{4}-\d{2}-\d{2}T.*(?:Z|[+-]\d{2}:\d{2})$/i.test(value)&&Number.isFinite(Date.parse(value));
  if(error||!Array.isArray(data)||!data.every(x=>{
   if(!x||!["id","kind","source","status"].every(k=>typeof x[k]==="string"&&x[k].trim().length>0)||!timestamp(x.created_at)||!timestamp(x.updated_at)||Date.parse(x.updated_at)<Date.parse(x.created_at))return false;
   const key=JSON.stringify([x.source,x.kind,x.id]);if(ids.has(key))return false;
   ids.add(key);return true;
  })||typeof window.NIPD_RENDER_REQUEST_LIST!=="function"){msg.textContent="Request records could not be verified.";return}
  window.NIPD_RENDER_REQUEST_LIST(panel,data);
 }catch(_){if(current())msg.textContent="Unable to retrieve requests."}
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){previous(id);clear();panel.hidden=id!=="requests";if(visible())render()};
document.addEventListener("visibilitychange",()=>{clear();if(visible())render()});
window.addEventListener("pagehide",clear);
window.addEventListener("pageshow",event=>{if(event.persisted){clear();if(visible())render()}});
})();
