/* Protected read-only request tracker; stale responses cannot cross sessions or navigation. */
(()=>{
const host=document.getElementById("module"),panel=document.createElement("section");
panel.id="nipdMyRequests";panel.className="ops-screen";panel.hidden=true;host?.append(panel);
let generation=0,subscribed=null;
const clear=()=>{++generation;panel.replaceChildren()};
const visible=()=>!panel.hidden&&!document.hidden;
function bind(client){
 if(subscribed===client)return;subscribed=client;
 client.auth.onAuthStateChange(()=>{clear();if(visible())setTimeout(render,0)});
}
async function render(){
 if(!visible())return;
 const client=window.NIPD_SECURE_CLIENT;if(client)bind(client);
 const token=++generation;
 const current=()=>token===generation&&visible();
 panel.replaceChildren();
 const title=document.createElement("h2");title.textContent="Request Tracker";
 const msg=document.createElement("p");msg.textContent="Loading your authorized submissions…";panel.append(title,msg);
 try{
  if(!client){msg.textContent="Secure data connection is unavailable.";return}
  const {data:{user},error:authError}=await client.auth.getUser();
  if(!current())return;
  if(authError||!user){msg.textContent="Sign in through Workforce Staging to view your own requests.";return}
  const {data,error}=await client.rpc("wf_my_requests_summary",{p_agency:window.NIPD_SECURE_AGENCY});
  if(!current())return;
  if(error||!Array.isArray(data)||!data.every(x=>x&&["id","kind","source","status"].every(k=>typeof x[k]==="string"&&x[k].length>0)&&Number.isFinite(Date.parse(x.created_at))&&Number.isFinite(Date.parse(x.updated_at)))||typeof window.NIPD_RENDER_REQUEST_LIST!=="function"){msg.textContent="Request records could not be verified.";return}
  window.NIPD_RENDER_REQUEST_LIST(panel,data);
 }catch(_){if(current())msg.textContent="Unable to retrieve requests."}
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){previous(id);clear();panel.hidden=id!=="requests";if(visible())render()};
document.addEventListener("visibilitychange",()=>{clear();if(visible())render()});
window.addEventListener("pagehide",clear);
})();
