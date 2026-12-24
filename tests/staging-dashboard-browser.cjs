// Local, mocked Chromium only. External requests are blocked; no production/staging data is accessed.
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const http=require("node:http");
const {chromium}=require("playwright");
const root=path.resolve(process.env.NIPD_SMOKE_ROOT||path.resolve(__dirname,".."));
const types={".html":"text/html",".js":"application/javascript",".mjs":"application/javascript",".css":"text/css",".png":"image/png",".jpg":"image/jpeg",".svg":"image/svg",".webp":"image/webp"};
const server=http.createServer((req,res)=>{
 const name=new URL(req.url,"http://127.0.0.1").pathname;
 const file=path.resolve(root,"."+name);
 if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){res.writeHead(404);res.end();return}
 res.writeHead(200,{"Content-Type":types[path.extname(file)]||"application/octet-stream","Cache-Control":"no-store"});res.end(fs.readFileSync(file));
});
const sdk=`export function createClient(){
 return {auth:{getUser:async()=>({data:{user:null},error:null}),getSession:async()=>({data:{session:null},error:null}),onAuthStateChange:()=>({data:{subscription:{unsubscribe(){}}}}),mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:"aal1"}})},signOut:async()=>({error:null})},rpc:async()=>({data:null,error:{message:"Fictional unauthenticated session"}})};
}`;
async function run(){
 await new Promise(resolve=>server.listen(0,"127.0.0.1",resolve));
 const base="http://127.0.0.1:"+server.address().port;
 const browser=await chromium.launch({headless:true,args:["--no-sandbox"]});
 try{
 for(const [label,viewport] of [["desktop",{width:1440,height:900}],["mobile-sized",{width:390,height:844}]]){
  const ctx=await browser.newContext({viewport});
  await ctx.route("**/*",route=>{
   const url=new URL(route.request().url());
   if(url.origin===base)return route.continue();
   if(url.hostname==="esm.sh"||url.hostname==="cdn.jsdelivr.net")return route.fulfill({status:200,contentType:"application/javascript",headers:{"access-control-allow-origin":"*"},body:sdk});
   return route.abort();
  });
  const page=await ctx.newPage(),errors=[];
  page.on("pageerror",e=>errors.push(e.message));
  // Exercise the shipped universal login, not the retired secure.html.
  const authPage=await ctx.newPage();
  const authSdk=`export function createClient(){
   const scenario=new URLSearchParams(location.search).get("scenario");let eventCallback;
   return {auth:{getUser:async()=>({data:{user:null},error:null}),getSession:async()=>{if(scenario==="recovery")eventCallback?.("PASSWORD_RECOVERY");return {data:{session:null},error:null}},onAuthStateChange:cb=>{eventCallback=cb;return {data:{subscription:{unsubscribe(){}}}}},resetPasswordForEmail:async(email,options)=>{window.__resetFixture={email,redirectTo:options.redirectTo};return {error:scenario==="error"?{message:"Fictional provider error"}:null}},updateUser:async({password})=>{window.__updatedFixture=password.length;return {error:null}},signOut:async({scope})=>{window.__logoutFixture=scope;return {error:null}},mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:"aal1"}})}}};
  }`;
  await authPage.route("https://esm.sh/**",r=>r.fulfill({status:200,contentType:"application/javascript",headers:{"access-control-allow-origin":"*"},body:authSdk}));
  await authPage.goto(base+"/leave-secure.html?scenario=accepted");
  await authPage.locator("#forgot").click();await authPage.locator("#resetEmail").fill("nipd-test-officer@example.invalid");
  await authPage.locator("#resetRequest button").first().click();
  await authPage.locator("#feedback").getByText(/Delivery is not confirmed/).waitFor();
  assert.deepEqual(await authPage.evaluate(()=>window.__resetFixture),{email:"nipd-test-officer@example.invalid",redirectTo:base+"/leave-secure.html?recovery=1"});
  await authPage.goto(base+"/leave-secure.html?scenario=error");
  await authPage.locator("#forgot").click();await authPage.locator("#resetEmail").fill("nipd-test-officer@example.invalid");
  await authPage.locator("#resetRequest button").first().click();
  await authPage.locator("#feedback").getByText(/Password recovery could not be completed/).waitFor();
  assert.equal(await authPage.locator("#resetRequest").isVisible(),true);
  await authPage.goto(base+"/leave-secure.html?recovery=1");
  await authPage.locator("#feedback").getByText(/Recovery link unavailable or expired/).waitFor();
  assert.equal(await authPage.locator("#recoveryForm").isHidden(),true);
  await authPage.goto(base+"/leave-secure.html?recovery=1&scenario=recovery");
  await authPage.locator("#newPassword").fill("fictional-test-password");await authPage.locator("#confirmPassword").fill("fictional-test-password");
  await authPage.locator("#recoveryForm button").first().click();
  await authPage.locator("#feedback").getByText(/Password changed/).waitFor();
  assert.equal(await authPage.evaluate(()=>window.__logoutFixture),"global");
  assert.equal(await authPage.locator("#newPassword").inputValue(),"");
  await authPage.close();
  console.log("PASS "+label+" current login reset request, provider error, expired callback and recovery sign-out");
  await page.goto(base+"/index.html");
  await page.waitForFunction(()=>typeof window.NIPD_SECURE_CLIENT!=="undefined"&&typeof window.NIPD_PROFILE_OPEN==="function");
  assert.equal(await page.locator("#role").count(),0);
  assert.equal(await page.locator('[data-nav="dashboard"]:visible').first().getAttribute("aria-current"),"page");
  assert.equal(await page.locator("#quickTiles img").count(),0,"daily links must not fetch favicons");
  assert.equal(await page.locator("#topAction").isHidden(),true);
  assert.equal(await page.locator('[data-nav="settings"]:visible').count(),0);
  assert.doesNotMatch(await page.locator("#dashboard").innerText(),/Sample Weekly Coverage|Demo Employee/);
  async function open(id){await page.locator('[data-nav="'+id+'"]:visible').first().click()}
  await open("leave");await page.locator("#leaveRoot").getByText(/Sign in with your authorized staging account/).waitFor();
  await open("schedule");await page.locator("#phase2cRoster").getByText(/Staffing data unavailable/).waitFor();
  await open("policies");await page.locator("#nipdPolicies").getByText(/Sign in with your NIPD account/).waitFor();
  assert.doesNotMatch(await page.locator("#nipdPolicies").innerText(),/Policy 418|Field Training Program/);
  await open("equipment");await page.locator("#moduleInfo").getByText(/No requests can be submitted here/).waitFor();
  await open("security");await page.locator("#moduleInfo").getByText(/remain unavailable/).waitFor();
  await open("court");await page.locator("#moduleInfo").getByText(/Do not enter real court records/).waitFor();
  await page.locator("#moduleCards").getByText("Department Court Calendar",{exact:true}).waitFor();
  await page.locator('[data-court-tab="entry"]').click();
  assert.equal(await page.getByLabel("Case number",{exact:true}).isDisabled(),true);
  assert.equal(await page.getByRole("button",{name:"Submit Subpoena",exact:true}).isDisabled(),true);
  await page.locator('[data-court-tab="calendar"]').click();
  try{await page.locator("#moduleCards .court-table th").filter({hasText:"Case number"}).waitFor({timeout:5000});}catch(e){throw new Error("Court table did not render; page errors: "+JSON.stringify(errors)+"; module: "+await page.locator("#moduleCards").innerText(),{cause:e})}
  assert.equal(await page.locator("#moduleCards .court-table th").filter({hasText:"Case number"}).getAttribute("scope"),"col");
  assert.equal(await page.getByRole("button",{name:"Print Court Schedule",exact:true}).isDisabled(),true);
  await page.locator('[data-court-tab="changes"]').click();
  assert.equal(await page.getByRole("button",{name:"Record Change",exact:true}).isDisabled(),true);
  assert.equal(await page.getByLabel("Reason for change",{exact:true}).isDisabled(),true);
  const courtResult=await page.evaluate(()=>{
   const host=document.createElement("div");document.body.append(host);
   const row={officer:"Fictional officer A",case_number:"TEST-COURT-01",court_type:"district",status:"scheduled",signed_at:null,hearing_at:"2027-01-05T05:30:00Z"};
   const rows=[{...row,id:"first"},{...row,id:"second",officer:"Fictional officer B",case_number:"TEST-COURT-02",court_type:"city",hearing_at:"2027-01-05T15:00:00Z"},{...row,id:"third",case_number:"TEST-CANCELLED",status:"cancelled",hearing_at:"2027-01-04T20:00:00Z"}];
   try{
    renderCourtSection(host,rows);host.querySelector('[data-court-tab="calendar"]').click();
    const date=host.querySelector('input[type="date"]');date.value="2027-01-04";date.dispatchEvent(new Event("change"));
    const text=()=>host.querySelector("tbody").innerText;
    const daily=text();
    const view=host.querySelectorAll("select")[1];view.value="Weekly";view.dispatchEvent(new Event("change"));const weekly=text();
    view.value="Monthly";view.dispatchEvent(new Event("change"));const monthly=text();
    const court=host.querySelectorAll("select")[0];court.value="City Court";court.dispatchEvent(new Event("change"));const city=text();
    court.value="All Courts";court.dispatchEvent(new Event("change"));const search=host.querySelector('input[type="search"]');search.value="test-court-01";search.dispatchEvent(new Event("input"));const filtered=text();
    search.value="";search.dispatchEvent(new Event("input"));const history=host.querySelector('input[type="checkbox"]');history.checked=true;history.dispatchEvent(new Event("change"));const historical=text();
    return {daily,weekly,monthly,city,filtered,historical,invalid:courtCalendarRows([{id:"bad"}],"2027-01-04","Daily","All Courts","",false)===null,
     duplicate:courtCalendarRows([rows[0],rows[0]],"2027-01-04","Daily","All Courts","",false)===null,
     ambiguous:courtCalendarRows([{...rows[0],hearing_at:"2027-01-04T23:30:00"}],"2027-01-04","Daily","All Courts","",false)===null,
     overflow:courtCalendarRows([{...rows[0],hearing_at:"2027-02-30T23:30:00Z"}],"2027-01-04","Daily","All Courts","",false)===null};
   }finally{host.remove()}
  });
  assert.match(courtResult.daily,/TEST-COURT-01/);assert.doesNotMatch(courtResult.daily,/TEST-COURT-02|TEST-CANCELLED/);
  assert.match(courtResult.weekly,/TEST-COURT-02/);assert.match(courtResult.monthly,/TEST-COURT-02/);
  assert.match(courtResult.city,/TEST-COURT-02/);assert.doesNotMatch(courtResult.city,/TEST-COURT-01/);
  assert.match(courtResult.filtered,/TEST-COURT-01/);assert.doesNotMatch(courtResult.filtered,/TEST-COURT-02/);
  assert.match(courtResult.historical,/TEST-CANCELLED/);assert.equal(courtResult.invalid,true);assert.equal(courtResult.duplicate,true);assert.equal(courtResult.ambiguous,true);assert.equal(courtResult.overflow,true);
  console.log("PASS "+label+" court calendar date ranges, filters, history and lock");
  await page.locator('[data-court-tab="mine"]').click();
  assert.equal(await page.getByRole("button",{name:"Sign and Acknowledge",exact:true}).isDisabled(),true);
  await page.locator('[data-court-tab="reminders"]').click();
  await page.locator("#moduleCards").getByText("24 hours before court",{exact:true}).waitFor();
  assert.equal(await page.locator("#moduleCards input:not(:disabled),#moduleCards select:not(:disabled)").count(),0);
  await open("directory");await page.locator("#phase3bDirectory").getByText(/Sign in through the NIPD secure login/).waitFor();
  await open("requests");await page.locator("#nipdMyRequests").getByText(/Sign in through Workforce Staging/).waitFor();
  const originalClient=await page.evaluate(()=>{
   window.__originalTrackerClient=window.NIPD_SECURE_CLIENT;
   window.__trackerRpcCount=0;window.__trackerLevel="aal1";
   const fixture={id:"fictional-request-id",kind:"Vacation",source:"Leave & Training",status:"approved",created_at:"2027-01-05T05:30:00Z",updated_at:"2027-01-05T06:30:00Z"};
   window.__trackerFixture=[fixture];
   window.NIPD_SECURE_CLIENT={auth:{
    getUser:async()=>({data:{user:{id:"fictional-employee"}},error:null}),
    mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:window.__trackerLevel},error:null})},
    onAuthStateChange:cb=>{window.__trackerChanged=cb;return {data:{subscription:{unsubscribe(){}}}}}
   },rpc:async()=>{window.__trackerRpcCount++;return {data:window.__trackerFixture,error:null}}};
   window.navigate("requests");return true;
  });
  assert.equal(originalClient,true);
  await page.locator("#nipdMyRequests").getByText(/Complete multifactor verification/).waitFor();
  assert.equal(await page.evaluate(()=>window.__trackerRpcCount),0);
  await page.evaluate(()=>{window.__trackerLevel="aal2";window.__trackerChanged("TOKEN_REFRESHED")});
  await page.locator("#nipdMyRequests").getByText(/Vacation · Leave & Training · Approved/).waitFor();
  assert.equal(await page.evaluate(()=>window.__trackerRpcCount),1);
  await page.evaluate(()=>{window.__trackerFixture=[window.__trackerFixture[0],window.__trackerFixture[0]];window.__trackerChanged("TOKEN_REFRESHED")});
  await page.locator("#nipdMyRequests").getByText(/Request records could not be verified/).waitFor();
  assert.equal(await page.locator("#nipdMyRequests .ops-item").count(),0);
  await page.evaluate(()=>{window.NIPD_SECURE_CLIENT=window.__originalTrackerClient;delete window.__originalTrackerClient});
  console.log("PASS "+label+" tracker MFA requirement and duplicate response rejection");
  await open("dashboard");assert.equal(await page.locator("#nipdMyRequests").isHidden(),true);
  // Exercise the actual shipped report component with a fictional authorized RPC payload.
  // Render real tracker component against fictional records matching the SQL integration contract.
  const tracker=await page.evaluate(()=>{
   const host=document.createElement("div");document.body.append(host);
   const common={created_at:"2026-12-01T06:00:00Z",updated_at:"2026-12-02T06:00:00Z"};
   try{
    window.NIPD_RENDER_REQUEST_LIST(host,[
     {...common,id:"leave",kind:"Vacation",source:"Leave & Training",status:"approved"},
     {...common,id:"coverage",kind:"Coverage Volunteer (v2)",source:"Shift Assignment",status:"receiving"},
     {...common,id:"time",kind:"Time Entry — training",source:"Shift Assignment",status:"superseded"},
     {...common,id:"denied",kind:"Training",source:"Leave & Training",status:"denied"}
    ]);
    const all=host.innerText,search=host.querySelector("input");
    search.value="coverage";search.dispatchEvent(new Event("input"));
    const filtered=host.querySelector(".ops-list").innerText;
    search.value="not present";search.dispatchEvent(new Event("input"));
    return {all,filtered,empty:host.querySelector(".ops-list").innerText};
   }finally{host.remove()}
  });
  assert.match(tracker.all,/Awaiting Receiving Supervisor/);
  assert.match(tracker.all,/Superseded/);
  assert.match(tracker.all,/Vacation.*Approved/);
  assert.match(tracker.filtered,/Coverage Volunteer/);
  assert.doesNotMatch(tracker.filtered,/Vacation|Superseded/);
  assert.match(tracker.empty,/No matching requests/);
  console.log("PASS "+label+" personal request status rendering and filtering");
  await page.emulateMedia({media:"print"});
  const printResult=await page.evaluate(async()=>{
   const {renderOvertime,printEmployeeReport}=await import("/overtime-report-interface.mjs");
   const host=document.createElement("div");document.body.append(host);
   const other=document.createElement("div");other.textContent="Fictional private unrelated record";document.body.append(other);
   const baseMetrics={worked_hours:19,projected_hours:23,continuous_hours:8,warning:false,blocked:false,categories:{patrol:8,overtime:2,security_detail:4,activated_on_call:1,training:3,division_assignment:5}};
   const data={authoritative:false,activation_locked:true,start:"2026-12-01T06:00:00Z",end:"2026-12-15T06:00:00Z",employees:[{employee_id:"first",employee:"Fictional first officer",rank:"Officer",metrics:baseMetrics,acknowledgments:[]},{employee_id:"second",employee:"Fictional second officer",rank:"Officer",metrics:baseMetrics,acknowledgments:[]}]};
   let captured=null,selected="first";
   const originalPrint=window.print;
   const draw=()=>{host.replaceChildren();renderOvertime(host,{data,day:"2026-12-01",selected,onSelect:id=>{selected=id;draw()},onDay:()=>{},onAck:()=>{},onPrint:printEmployeeReport})};
   try{
    draw();
    const pick=host.querySelector("select");pick.value="second";pick.dispatchEvent(new Event("change"));
    window.print=()=>{const clone=document.getElementById("workHoursPrintCopy");captured={text:clone.innerText,otherHidden:getComputedStyle(other).display==="none",reportVisible:getComputedStyle(clone).display==="block",controls:clone.querySelectorAll("button,input,select,textarea").length}};
    host.querySelector("button").click();
    const cleaned=!document.getElementById("workHoursPrintCopy")&&!document.body.classList.contains("work-hours-print");
    host.replaceChildren();renderOvertime(host,{data:null,day:"2026-12-01",selected:"",onSelect:()=>{},onDay:()=>{},onAck:()=>{},onPrint:printEmployeeReport});
    return {...captured,cleaned,emptyDisabled:host.querySelector("button").disabled};
   }finally{window.print=originalPrint;host.remove();other.remove()}
  });
  assert.equal(printResult.otherHidden,true);
  assert.equal(printResult.reportVisible,true);
  assert.equal(printResult.controls,0);
  assert.equal(printResult.cleaned,true);
  assert.equal(printResult.emptyDisabled,true);
  assert.match(printResult.text,/Fictional second officer/);
  assert.doesNotMatch(printResult.text,/Fictional first officer|Fictional private unrelated record/);
  assert.match(printResult.text,/Recorded actual: 19.00 h.*Projected: 23.00 h/);
  assert.match(printResult.text,/Not payroll certified/);
  for(const label of ["Regular patrol","Overtime","Security details","Activated on-call","Training","Additional division"])assert.ok(printResult.text.includes(label),label);
  await page.emulateMedia({media:"screen"});
  console.log("PASS "+label+" selected employee print isolation and all six work categories");
  assert.deepEqual(errors,[],label+" runtime errors");
  console.log("PASS "+label+" dashboard navigation and unauthenticated module locks");
  await ctx.close();
 }
 }finally{await browser.close()}
}
run().then(()=>server.close(),e=>{console.error(e);server.close();process.exitCode=1});
