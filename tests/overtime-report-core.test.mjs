import test from "node:test";
import assert from "node:assert/strict";
import {workBounds,workPayload,hourStatus,CATEGORIES} from "../overtime-report-core.mjs";
test("14 calendar days in winter",()=>assert.deepEqual(workBounds("2026-12-01"),{p_start:"2026-12-01T06:00:00.000Z",p_end:"2026-12-15T06:00:00.000Z"}));
test("spring DST window",()=>assert.equal((Date.parse(workBounds("2026-03-01").p_end)-Date.parse(workBounds("2026-03-01").p_start))/3600000,335));
test("fall DST window",()=>assert.equal((Date.parse(workBounds("2026-10-25").p_end)-Date.parse(workBounds("2026-10-25").p_start))/3600000,337));
test("activation fail closed",()=>{assert.equal(workPayload({authoritative:false,activation_locked:false,employees:[]}),null);assert.ok(workPayload({authoritative:false,activation_locked:true,employees:[]}));assert.equal(workPayload({authoritative:false,activation_locked:true,employees:[{}]}),null)});
test("valid report and malformed hours",()=>{const r={employee_id:"test",employee:"Synthetic",metrics:{projected_hours:125,worked_hours:80,continuous_hours:12,warning:true,blocked:false},acknowledgments:[]};const p={authoritative:false,activation_locked:true,employees:[r]};assert.ok(workPayload(p));r.metrics.projected_hours=-1;assert.equal(workPayload(p),null)});
test("restriction takes priority",()=>{assert.equal(hourStatus({blocked:true,warning:true}),"18-hour restriction");assert.equal(hourStatus({blocked:false,warning:true}),"120-hour warning");assert.equal(Object.keys(CATEGORIES).length,6)});
