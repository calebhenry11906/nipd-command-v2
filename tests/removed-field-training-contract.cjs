"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const root=path.resolve(__dirname,"..");
const html=fs.readFileSync(path.join(root,"index.html"),"utf8");
for(const filename of ["ftep-access.js","ftep-dor.js","ftep-access.css"]){
 assert.equal(fs.existsSync(path.join(root,filename)),false,filename+" should have been removed");
 assert.equal(html.includes(filename),false,filename+" must not be loaded");
}
assert.doesNotMatch(html,/id:"ftep"|data-nav="ftep"|NIPD_FTEP|Field Training Officer program|Field Training & Evaluation Program/);
assert.match(html,/id:"leave",icon:[^\n]+name:"Leave & Training"/);
assert.match(html,/id:"directory"/);
assert.match(html,/id:"settings"/);
console.log("PASS Field Training feature removed from navigation and application sources");
