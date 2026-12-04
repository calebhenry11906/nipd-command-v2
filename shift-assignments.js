/* Protected staging module mount. Legacy browser-only prototype logic retired. */
(()=>{
"use strict";
const module=document.getElementById("module");if(!module)return;
const root=document.createElement("section");root.id="assignmentRoot";root.className="assign-root";module.insertAdjacentElement("afterend",root);
const previous=window.navigate;
window.navigate=function(id){
 previous(id);
 root.classList.toggle("active",id==="schedule");
 if(id==="schedule"){
  module.classList.remove("active");
  document.getElementById("title").textContent="Shift Assignment";
  document.getElementById("subtitle").textContent="Protected staffing and scheduling diagnostics";
 }
};
})();
