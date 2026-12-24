import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
const source=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('dashboard no longer exposes demo roles, fake request submission, or legacy operational scripts',()=>{
 const html=source('index.html');
 assert.doesNotMatch(html,/id="role"|Submit Demo Request|Sample Weekly Coverage|Policy 418|const samples=|src="(?:equipment|security-details|timesheets)\.js"/i);
 assert.match(html,/src="phase2c-roster.js"/);
 assert.match(html,/src="phase2b-leave.js"/);
 assert.match(html,/src="phase4-policy-library.js"/);
 const inline=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
 assert.ok(inline.length>0);
 for(const match of inline)new vm.Script(match[1]);
});
test('retired policy sample is not rendered and old directory tabs do not call demo actions',()=>{
 assert.doesNotMatch(source('policies-directives.js'),/Policy 418|Field Training Program|Preview Signed Receipt/i);
 assert.doesNotMatch(source('employee-directory.js'),/else if\(tab==="Attendance"\)attendance\(\)|else if\(tab==="Personnel Administration"\)admin\(\)/);
});
const tick=()=>new Promise(resolve=>setImmediate(resolve));
function mock(){
 class Element{
  constructor(tag){this.tag=tag;this.children=[];this.hidden=false;this.textContent=''}
  append(...children){this.children.push(...children)}
  replaceChildren(...children){this.children=children}
 }
 const host=new Element('main'),handlers={},events={},responses=[],renders=[],timers=[];
 let authListener;
 let user={id:'fictional-a'},assurance='aal2';
 const document={hidden:false,getElementById:()=>host,createElement:tag=>new Element(tag),addEventListener:(n,fn)=>{handlers[n]=fn}};
 const client={auth:{getUser:async()=>({data:{user},error:null}),mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:assurance},error:null})},onAuthStateChange:fn=>{authListener=fn;return {data:{subscription:{unsubscribe(){}}}}}},rpc:()=>new Promise(resolve=>responses.push(resolve))};
 const window={navigate:()=>{},NIPD_SECURE_CLIENT:client,NIPD_SECURE_AGENCY:'fictional-agency',NIPD_RENDER_REQUEST_LIST:(_,data)=>renders.push(data),addEventListener:(n,fn)=>events[n]=fn};
 vm.runInNewContext(source('my-requests-center.js'),{document,window,setTimeout:fn=>timers.push(fn)});
 return {window,document,handlers,events,responses,renders,timers,panel:host.children[0],setAssurance:next=>{assurance=next},changeSession:next=>{user=next;authListener?.('SIGNED_OUT',null)}};
}
test('request tracker accepts current response',async()=>{
 const m=mock();m.window.navigate('requests');await tick();
 assert.equal(m.responses.length,1);m.responses[0]({data:[{id:'a',kind:'Vacation',source:'Leave & Training',status:'approved',created_at:'2026-12-01T06:00:00Z',updated_at:'2026-12-02T06:00:00Z'}],error:null});await tick();
 assert.equal(m.renders.length,1);
});
test('request tracker rejects response after navigation away',async()=>{
 const m=mock();m.window.navigate('requests');await tick();m.window.navigate('dashboard');
 m.responses[0]({data:[{id:'private'}],error:null});await tick();
 assert.equal(m.renders.length,0);assert.equal(m.panel.children.length,0);
});
test('request tracker invalidates an in-flight read on signout',async()=>{
 const m=mock();m.window.navigate('requests');await tick();m.changeSession(null);
 m.responses[0]({data:[{id:'private'}],error:null});await tick();
 assert.equal(m.renders.length,0);assert.equal(m.panel.children.length,0);
});
test('request tracker clears records when page becomes hidden',async()=>{
 const m=mock();m.window.navigate('requests');await tick();m.document.hidden=true;m.handlers.visibilitychange();
 m.responses[0]({data:[{id:'private'}],error:null});await tick();
 assert.equal(m.renders.length,0);assert.equal(m.panel.children.length,0);
});

test('request tracker rejects invalid response instead of displaying a false empty state',async()=>{
 const m=mock();m.window.navigate('requests');await tick();
 m.responses[0]({data:{unexpected:true},error:null});await tick();
 assert.equal(m.renders.length,0);assert.match(m.panel.children[1].textContent,/could not be verified/);
});
test('request tracker never calls the protected RPC at AAL1',async()=>{
 const m=mock();m.setAssurance("aal1");m.window.navigate("requests");await tick();
 assert.equal(m.responses.length,0);assert.match(m.panel.children[1].textContent,/Complete multifactor verification/);
});
test('request tracker rejects duplicate records',async()=>{
 const m=mock();m.window.navigate('requests');await tick();
 const row={id:"same",kind:"Vacation",source:"Leave & Training",status:"approved",created_at:"2026-12-01T06:00:00Z",updated_at:"2026-12-02T06:00:00Z"};
 m.responses[0]({data:[row,row],error:null});await tick();
 assert.equal(m.renders.length,0);assert.match(m.panel.children[1].textContent,/could not be verified/);
});
test('request tracker refreshes instead of restoring cached data after history navigation',async()=>{
 const m=mock();m.window.navigate('requests');await tick();
 m.responses[0]({data:[],error:null});await tick();assert.equal(m.renders.length,1);
 m.events.pagehide();assert.equal(m.panel.children.length,0);m.events.pageshow({persisted:true});await tick();
 assert.equal(m.responses.length,2);
});
function dashboardMock(){
 class Element{
  constructor(){this.children=[];this.textContent="";this.classList={contains:()=>true}}
  append(...nodes){this.children.push(...nodes)}
  replaceChildren(...nodes){this.children=nodes}
 }
 const nodes=Object.fromEntries(["dashboard","title","pendingCount","records"].map(k=>[k,new Element()]));
 const events={},docEvents={},responses=[],timers=[];let signedIn=true,assurance="aal2",active=true,listener;
 nodes.dashboard.classList.contains=()=>active;
 const document={hidden:false,getElementById:k=>nodes[k],createElement:()=>new Element(),addEventListener:(k,f)=>{docEvents[k]=f}};
 const db={auth:{getUser:async()=>({data:{user:signedIn?{id:"fictional"}:null},error:null}),mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:assurance}})},onAuthStateChange:f=>{listener=f}},rpc:(name)=>new Promise(resolve=>responses.push({name,resolve}))};
 const window={navigate:id=>{active=id==="dashboard"},addEventListener:(k,f)=>{events[k]=f}};
 const body=source("dashboard-identity.js").slice(source("dashboard-identity.js").indexOf("let sequence="));
 vm.runInNewContext(body,{document,db,agency:"fictional",window,setTimeout:f=>timers.push(f)});
 return {nodes,window,document,docEvents,responses,timers,signOut:()=>{signedIn=false;listener()},setAssurance:v=>{assurance=v;listener()}};
}
const dashRecord=(id,status)=>({id,kind:"Fictional request "+id,source:"Leave & Training",status,created_at:"2026-12-01T05:00:00Z",updated_at:"2026-12-01T06:00:00Z"});
test("dashboard displays only valid own request summary and clears immediately on signout",async()=>{
 const m=dashboardMock();await tick();
 assert.equal(m.responses.length,2);
 m.responses.find(x=>x.name==="wf_dashboard_identity").resolve({data:{rank:"Officer",last_name:"Fictional"}});
 m.responses.find(x=>x.name==="wf_my_requests_summary").resolve({data:[dashRecord("1","pending"),dashRecord("2","approved")]});
 await tick();assert.equal(m.nodes.pendingCount.textContent,"1");assert.match(m.nodes.title.textContent,/Officer Fictional/);
 assert.equal(m.nodes.records.children[1].children.length,2);
 m.signOut();assert.equal(m.nodes.pendingCount.textContent,"—");assert.equal(m.nodes.title.textContent,"Department Dashboard");assert.equal(m.nodes.records.children.length,1);
});
test("dashboard discards late response after navigation",async()=>{
 const m=dashboardMock();await tick();m.window.navigate("requests");
 for(const r of m.responses)r.resolve({data:r.name==="wf_dashboard_identity"?{rank:"Officer",last_name:"Private"}:[dashRecord("1","pending")]});
 await tick();assert.equal(m.nodes.pendingCount.textContent,"—");assert.equal(m.window.NIPD_DASHBOARD_TITLE,"Department Dashboard");
});
test("dashboard never reports malformed records as zero pending",async()=>{
 const m=dashboardMock();await tick();
 for(const r of m.responses)r.resolve({data:r.name==="wf_dashboard_identity"?{rank:"Officer",last_name:"Fictional"}:[{status:"pending"}]});
 await tick();assert.equal(m.nodes.pendingCount.textContent,"—");
});

test("dashboard rejects duplicate pending records rather than overcounting",async()=>{
 const m=dashboardMock();await tick();
 for(const r of m.responses)r.resolve({data:r.name==="wf_dashboard_identity"?{rank:"Officer",last_name:"Fictional"}:[dashRecord("1","pending"),dashRecord("1","pending")]});
 await tick();assert.equal(m.nodes.pendingCount.textContent,"—");
});
