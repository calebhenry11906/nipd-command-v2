/* Protected policy-library mount. Obsolete acknowledgment preview is not an operational workflow. */
(()=>{
"use strict";
const root=document.createElement("section");root.id="nipdPolicies";root.className="pol-root";root.hidden=true;
const module=document.getElementById("module");if(!module)return;module.append(root);
function mount(id){
 const active=id==="policies";root.hidden=!active;
 if(active){const generic=module.querySelector(":scope > .panel");if(generic)generic.hidden=true;}
 else root.replaceChildren();
}
const previous=window.navigate;
if(typeof previous==="function")window.navigate=function(id){previous(id);mount(id)};
})();
