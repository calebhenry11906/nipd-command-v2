// Read-only source contract tests, no DB connection or real records.
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const read=name=>fs.readFileSync(path.resolve(__dirname,"..",name),"utf8");
const html=read("index.html");
const start=html.indexOf("function courtCalendarRows("),end=html.indexOf("function renderCourtSection(",start);
assert.ok(start>=0&&end>start);
const calendar=vm.runInNewContext(html.slice(start,end)+"\ncourtCalendarRows");
const row={id:"test-1",officer:"Fictional officer",case_number:"TEST-CASE",court_type:"city",status:"scheduled",signed_at:null,hearing_at:"2027-01-05T05:30:00Z"};
const find=rows=>calendar(rows,"2027-01-04","Daily","All Courts","",false);
assert.equal(find([row]).length,1,"Central-time midnight boundary");
assert.equal(find([{...row,hearing_at:"2027-01-04T23:30:00-06:00"}]).length,1,"Explicit offset permitted");
assert.equal(find([row,row]),null,"Duplicate ID rejected");
assert.equal(find([{...row,hearing_at:"2027-01-04T23:30:00"}]),null,"Local time ambiguous");
assert.equal(find([{...row,hearing_at:"2027-02-30T23:30:00Z"}]),null,"Invalid date");
assert.equal(find([{...row,signed_at:"2027-01-04"}]),null,"Ambiguous receipt date");
assert.equal(find([{...row,status:"cancelled"}]).length,0,"Cancelled omitted");
assert.equal(find([{...row,officer:"  "}]),null,"Blank officer rejected");
assert.equal(calendar([row],"2027-02-30","Daily","All Courts","",false),null,"Invalid filter date");
console.log("PASS court calendar nine bounded validation cases");
const links=read("daily-links.js");
assert.doesNotMatch(links,/favicon\.ico|google\.com\/s2\/favicons|\bimg\.src\b/);
assert.match(links,/noopener noreferrer/);
console.log("PASS bookmark source contains no automatic external favicon requests");
class Element {
 constructor(){this.children=[];this.hidden=false;this.textContent=""}
 append(...nodes){this.children.push(...nodes)}
 replaceChildren(...nodes){this.children=[...nodes]}
}
const documentEvents={},windowEvents={};const moduleElement=new Element();
const doc={hidden:false,getElementById:()=>moduleElement,createElement:()=>new Element(),addEventListener:(k,v)=>documentEvents[k]=v};
const clock=()=>new Promise(r=>setTimeout(r,10));
async function verifyTracker(){
 let result=[],callback,mode="aal1",calls=0,renders=0,unsubscribed=0;
 let resolveRpc;
 const record={id:"test",kind:"Vacation",source:"Leave & Training",status:"approved",created_at:"2027-01-01T06:00:00Z",updated_at:"2027-01-01T07:00:00Z"};
 const client={auth:{getUser:async()=>({data:{user:{id:"fictional"}},error:null}),mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:mode},error:null})},onAuthStateChange:cb=>{callback=cb;return {data:{subscription:{unsubscribe(){unsubscribed++}}}}}},rpc:async()=>{calls++;if(result==="delayed")return new Promise(r=>resolveRpc=r);return {data:result,error:null}}};
 const win={navigate(){},NIPD_SECURE_CLIENT:client,NIPD_SECURE_AGENCY:"fictional-agency",NIPD_RENDER_REQUEST_LIST:(host,items)=>{renders++;host.replaceChildren({textContent:items.map(x=>x.id).join(",")})},addEventListener:(k,v)=>windowEvents[k]=v};
 vm.runInNewContext(read("my-requests-center.js"),{window:win,document:doc,setTimeout,Date,Set,JSON});
 const panel=moduleElement.children[0],message=()=>panel.children.map(x=>x.textContent).join(" ");
 win.navigate("requests");await clock();
 assert.equal(calls,0);assert.match(message(),/Complete multifactor/);
 mode="aal2";result=[record];callback("TOKEN_REFRESHED");await clock();
 assert.equal(calls,1);assert.equal(renders,1);assert.match(message(),/test/);
 result=[record,record];callback("TOKEN_REFRESHED");await clock();
 assert.equal(renders,1);assert.match(message(),/could not be verified/);
 result=[{...record,updated_at:"2027-01-01T05:00:00Z"}];callback("TOKEN_REFRESHED");await clock();
 assert.equal(renders,1);assert.match(message(),/could not be verified/);
 result="delayed";callback("TOKEN_REFRESHED");await clock();assert.equal(typeof resolveRpc,"function");
 win.navigate("dashboard");resolveRpc({data:[record],error:null});await clock();
 assert.equal(renders,1);assert.equal(panel.children.length,0);
 result=[record];win.navigate("requests");await clock();assert.equal(renders,2);
 windowEvents.pagehide();assert.equal(panel.children.length,0);
 windowEvents.pageshow({persisted:true});await clock();assert.equal(renders,3);
 win.NIPD_SECURE_CLIENT=null;win.navigate("requests");await clock();assert.equal(unsubscribed,1);assert.match(message(),/connection is unavailable/);
 console.log("PASS tracker MFA, duplicate/malformed rejection, stale response, page restoration, subscription cleanup");
}
verifyTracker().catch(e=>{console.error(e);process.exitCode=1});
