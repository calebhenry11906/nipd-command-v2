"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const root=path.join(__dirname,"..");
const model=require(path.join(root,"shift-rotation-planner.js"));
const ui=fs.readFileSync(path.join(root,"shift-authoritative.js"),"utf8");
const html=fs.readFileSync(path.join(root,"index.html"),"utf8");
const css=fs.readFileSync(path.join(root,"shift-authoritative.css"),"utf8");
const anchor="2026-11-30"; // Monday only; phase is explicitly editable, not certified.
assert.equal(model.monday(anchor),anchor);
assert.equal(model.monday("2026-12-06"),"2026-11-30");
assert.equal(model.monday("2026-13-40"),null);
assert.equal(model.isWorking("bad",anchor,"A"),null);
assert.equal(model.isWorking(anchor,"2026-12-01","A"),null);
const expectedA=[false,false,true,true,false,false,false,true,true,false,false,true,true,true];
const expectedB=expectedA.map(x=>!x);
const rows=model.rows(anchor,anchor);
assert.equal(rows.length,14);
for(let i=0;i<14;i++){
 assert.equal(rows[i].shifts.find(s=>s.name==="Alpha").working,expectedA[i],"Alpha day "+i);
 assert.equal(rows[i].shifts.find(s=>s.name==="Bravo").working,expectedA[i],"Bravo day "+i);
 assert.equal(rows[i].shifts.find(s=>s.name==="Charlie").working,expectedB[i],"Charlie day "+i);
 assert.equal(rows[i].shifts.find(s=>s.name==="Delta").working,expectedB[i],"Delta day "+i);
}
assert.equal(model.isWorking("2026-12-14",anchor,"A"),false,"repeats every 14 days");
assert.equal(model.isWorking("2026-12-16",anchor,"A"),true);
assert.equal(model.isWorking("2026-11-25",anchor,"A"),false,"previous-week parity");
assert.equal(model.addDays("2026-11-30",14),"2026-12-14");
assert.equal(model.addDays("2026-03-07",2),"2026-03-09","DST-safe calendar math");
assert.match(html,/src="shift-rotation-planner\.js/);
assert.ok(html.indexOf('src="shift-rotation-planner.js')<html.indexOf('src="shift-authoritative.js'),"planner must load first");
assert.match(ui,/renderRotation\(box\)/);
assert.match(ui,/Rotation phase reference Monday/);
assert.match(ui,/not certified assignments/i);
assert.match(ui,/NOT VERIFIED/);
assert.match(ui,/Leave, training, shift swaps, overtime, absences and relief have NOT been reconciled/);
assert.match(ui,/Minimum planned shift staffing: 5/);
assert.match(ui,/db\.rpc\("wf_leave_overview"/);
assert.match(ui,/approved_calendar/);
assert.match(ui,/Approved leave and training/);
assert.match(ui,/Coverage status remains unknown/);
assert.match(ui,/No matching authorized approved records returned/);
assert.match(ui,/this does not establish which shift hours are affected/);

assert.match(css,/as-rotation-table/);
assert.doesNotMatch(ui,/localStorage|sessionStorage/);
console.log("PASS two-week Alpha Bravo Charlie Delta rotation calculation and fail-closed preview contract");
