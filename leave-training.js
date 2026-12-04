/* Protected staging module mount. Legacy browser-only prototype logic retired. */
(()=>{
"use strict";
const module=document.getElementById("module");if(!module)return;
const root=document.createElement("section");root.id="leaveRoot";root.className="lt-root";module.insertAdjacentElement("afterend",root);
const previous=window.navigate;
window.navigate=function(id){
 previous(id);
 root.classList.toggle("active",id==="leave");
 if(id==="leave"){
  module.classList.remove("active");
  document.getElementById("title").textContent="Leave & Training";
  document.getElementById("subtitle").textContent="Protected leave and training";
 }
};
})();
