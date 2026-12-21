const vm=require('node:vm'),assert=require('node:assert/strict'),fs=require('node:fs');
const nodes={};const document={getElementById:id=>nodes[id]??=( {value:'',innerHTML:'',textContent:'',addEventListener(){},focus(){},showModal(){},close(){}} ),querySelectorAll:()=>[],addEventListener(){}};
const ctx=vm.createContext({document,window:{scrollTo(){},print(){}},console,assert});
vm.runInContext(fs.readFileSync(__dirname+'/demo.js','utf8'),ctx);
vm.runInContext(`
const go=(p,id)=>{persona=p;page=id;render();return $("screen").innerHTML};
for(const m of modules){assert.ok(go("admin",m[0]).includes("page-title"),m[2])}
assert.equal(modules.length,17);
assert.equal(countStaff(days[0],"Alpha").count,4);
persona="sgt";action("approve","102");assert.equal(state.requests.find(r=>r.id===102).status,"second");action("approve","102");assert.equal(state.requests.find(r=>r.id===102).status,"second");
persona="lt";action("approve","102");assert.equal(state.requests.find(r=>r.id===102).status,"approved");assert.equal(countStaff(days[0],"Alpha").count,5);
persona="sgt";action("approve","101");persona="lt";action("approve","101");assert.equal(state.requests.find(r=>r.id===101).status,"approved");assert.equal(countStaff(days[2],"Alpha").count,4);
persona="officer";let transfer=submitRequest("transfers",{day:days[0],shift:"Alpha",destination:"Bravo"});persona="sgt";action("approve",transfer.id);persona="lt";action("approve",transfer.id);assert.equal(countStaff(days[0],"Alpha").count,4);assert.equal(countStaff(days[0],"Bravo").count,6);
persona="officer";let time=submitRequest("overtime",{day:days[0],shift:"Alpha",hours:4});assert.throws(()=>submitRequest("overtime",{day:days[1],shift:"Alpha",hours:19}));assert.throws(()=>submitRequest("overtime",{day:days[0],shift:"Alpha",hours:4}));persona="sgt";action("approve",time.id);assert.equal(time.status,"approved");
persona="officer";let equipment=submitRequest("equipment",{day:days[0],shift:"Alpha",item:"Portable radio"});persona="sgt";action("approve",equipment.id);persona="admin";action("issue",equipment.id);assert.ok(state.equipmentIssued.includes(equipment.id));
persona="officer";action("release-detail","1");persona="officer2";action("pickup","1");const pickup=state.requests[0];persona="sgt";action("approve",pickup.id);persona="lt";action("approve",pickup.id);assert.equal(state.details[0].owner,"officer2");
persona="officer";action("oncall",days[0]);persona="officer2";action("oncall",days[0]);assert.equal(state.oncall[days[0]],"officer");
persona="officer";action("court-ack","1");assert.equal(state.court[0].signed,true);persona="records";action("court-change","1");dialogAction({date:days[5],time:"10:00"});assert.equal(state.court[0].signed,false);assert.ok(state.court[0].history[1].includes("acknowledged"));persona="officer";action("court-ack","1");assert.equal(state.court[0].signed,true);
persona="officer";action("policy","P-001");dialogAction({ack:"yes"});assert.ok(state.policyAcks["officer|P-001"]);
persona="sgt";action("draft","");const draft=state.drafts[0];persona="admin";action("certify",draft.id);assert.equal(draft.certified,true);
persona="admin";action("suspend","officer");assert.ok(go("officer","directory").includes("Fictional session restricted"));persona="admin";action("suspend","officer");action("revoke","officer");assert.ok(go("officer","directory").includes("Fictional session restricted"));action("auth-step","Password");assert.ok(active());
assert.ok(!go("outside","directory").includes("Demo Morgan"));assert.ok(go("outside","staffing").includes("No agency A records exposed"));
persona="officer";action("read-all","");assert.ok(state.notifications.filter(n=>n.to==="officer").every(n=>n.read));
state=fresh();assert.equal(state.requests.length,3);assert.equal(state.drafts.length,0);
`,ctx);
console.log('PASS: all 17 module renderers; cross-module fixture workflow model (coverage, transfer, leave, time, issuance, detail pickup, on-call, court, policy, schedule, account gates, notifications and reset). No browser/backend acceptance implied.');
