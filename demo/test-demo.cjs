const {chromium}=require('playwright');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
 const desktop=await browser.newPage({viewport:{width:1440,height:900}}), failures=[],network=[];
 desktop.on('pageerror',err=>failures.push(err.message));desktop.on('console',m=>{if(m.type()==='error')failures.push(m.text())});desktop.on('request',r=>{if(!r.url().startsWith('http://127.0.0.1:8765/'))network.push(r.url())});
 await desktop.goto('http://127.0.0.1:8765/');const modules=await desktop.locator('#nav [data-act=nav]').evaluateAll(bs=>bs.map(b=>b.dataset.value));
 const openModule=async(root,id)=>{const item=root.locator('[data-value="'+id+'"]');if(!await item.isVisible())await item.locator('xpath=ancestor::div[contains(@class,"nav-group")]').locator('[data-group-toggle]').click();await item.click()};
 const nav=async id=>openModule(desktop.locator('#nav'),id);
 const role=async id=>desktop.selectOption('#persona',id);
 const click=async(action,value)=>{let loc=desktop.locator('[data-act="'+action+'"]'+(value===undefined?'':'[data-value="'+value+'"]'));await loc.first().click()};
 const contains=async text=>assert.ok((await desktop.locator('#screen').innerText()).includes(text),text);
 const status=async text=>assert.ok((await desktop.locator('#status').innerText()).includes(text),text);
 const submit=async()=>desktop.locator('#dialog-submit').click();
 for(const id of modules){await nav(id);assert.ok(await desktop.locator('#page-title').isVisible(),id);}
 assert.equal(modules.length,17);
 const schedule=desktop.locator('#nav [data-group-toggle=scheduling]');await schedule.hover();assert.equal(await schedule.getAttribute('aria-expanded'),'true');await desktop.locator('#main').hover();assert.equal(await schedule.getAttribute('aria-expanded'),'false');
 await nav('dashboard');await desktop.screenshot({path:'/tmp/nipd-demo-desktop.png'});
 // two-stage coverage, linked staffing
 await nav('staffing');await contains('4 / 5');await role('officer2');await nav('coverage');await contains('Alpha coverage');await role('sgt');await click('approve','102');await status('Awaiting final review');await role('lt');await click('approve','102');await status('Approved');await nav('staffing');await contains('5 / 5');
 // leave approval and status
 await role('sgt');await nav('leave');await click('approve','101');await role('lt');await click('approve','101');await role('officer');await nav('requests');await contains('Approved');
 // submit new vacation and deny
 await nav('leave');await click('new','leave');await desktop.locator('[name=day]').selectOption('2027-01-08');await submit();await status('Fictional request submitted');await role('sgt');await click('deny','104');await status('Denied');
 // transfer flow
 await role('officer');await nav('transfers');await click('new','transfers');await submit();await status('Fictional request submitted');await role('sgt');await click('approve','105');await role('lt');await click('approve','105');await status('Approved');
 // overtime
 await role('officer');await nav('overtime');await click('new','overtime');await desktop.locator('[name=hours]').fill('5');await submit();await role('sgt');await click('approve','106');await status('Approved');
 // equipment and issue
 await role('officer');await nav('equipment');await click('new','equipment');await submit();await role('sgt');await click('approve','107');await role('admin');await click('issue','107');await status('Item issued');
 // detail release + pickup + review
 await role('officer');await nav('security');await click('release-detail','1');await role('officer2');await click('pickup','1');await role('sgt');await click('approve','108');await role('lt');await click('approve','108');await contains('Demo Taylor');
 // oncall, policy, court, schedule
 await role('officer');await nav('oncall');await click('oncall','2027-01-04');await status('volunteered');await nav('policies');await click('policy','P-001');await desktop.locator('[name=ack]').selectOption('yes');await submit();await contains('Acknowledged');
 await nav('court');await click('court-ack','1');await contains('Acknowledged');await role('records');await click('court-change','1');await desktop.locator('[name=date]').selectOption('2027-01-09');await submit();await status('rescheduled');await role('officer');await contains('Rescheduled');await click('court-ack','1');await contains('Acknowledged');
 await role('sgt');await nav('shifts');await click('draft');await role('admin');await click('certify','109');await contains('Demo certified');
 await nav('admin');await click('suspend','officer');await role('officer');await contains('Fictional session restricted');await nav('auth');await click('auth-step','Password');await status('denied');await role('admin');await nav('admin');await click('suspend','officer');await click('revoke','officer');await role('officer');await contains('Fictional session restricted');await nav('auth');await click('auth-step','Password');await status('demonstration completed');
 await role('outside');await nav('directory');await contains('Demo Skyler');assert.ok(!(await desktop.locator('#screen').innerText()).includes('Demo Morgan'));await nav('staffing');await contains('No agency A records exposed');
 await role('officer');await nav('notifications');await click('read-all');await status('marked read');await desktop.locator('#reset').click();await desktop.locator('[name=confirm]').selectOption('yes');await submit();await status('Demo reset');
 assert.deepEqual(network,[]);assert.deepEqual(failures,[]);
 const mobile=await browser.newPage({viewport:{width:390,height:844},isMobile:true,deviceScaleFactor:1,hasTouch:true});await mobile.goto('http://127.0.0.1:8765/');await mobile.screenshot({path:'/tmp/nipd-demo-mobile.png'});
 for(const id of modules){await mobile.locator('#mobile-toggle').click();await openModule(mobile.locator('#mobile'),id);assert.ok(await mobile.locator('#page-title').isVisible());assert.ok(await mobile.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),id+' mobile overflow');}
 await browser.close();console.log('PASS desktop and mobile: 17 modules, linked request/approval, staffing, overtime, equipment, security details, on-call, policy acknowledgment, court reschedule, master schedule, suspension/revocation, agency isolation, notifications and reset; no external requests or console errors');
})().catch(err=>{console.error(err);process.exit(1)});
