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
 let user={id:'fictional-a'};
 const document={hidden:false,getElementById:()=>host,createElement:tag=>new Element(tag),addEventListener:(n,fn)=>{handlers[n]=fn}};
 const client={auth:{getUser:async()=>({data:{user},error:null}),onAuthStateChange:fn=>{authListener=fn}},rpc:()=>new Promise(resolve=>responses.push(resolve))};
 const window={navigate:()=>{},NIPD_SECURE_CLIENT:client,NIPD_SECURE_AGENCY:'fictional-agency',NIPD_RENDER_REQUEST_LIST:(_,data)=>renders.push(data),addEventListener:(n,fn)=>events[n]=fn};
 vm.runInNewContext(source('my-requests-center.js'),{document,window,setTimeout:fn=>timers.push(fn)});
 return {window,document,handlers,events,responses,renders,timers,panel:host.children[0],changeSession:next=>{user=next;authListener?.('SIGNED_OUT',null)}};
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