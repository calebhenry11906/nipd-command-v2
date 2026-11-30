import test from "node:test";
import assert from "node:assert/strict";
import {localDay,range,move,rosterFor,staffingStatus} from "../staffing-board-core.mjs";
test("Chicago calendar date remains correct across midnight UTC",()=>assert.equal(localDay(new Date("2026-12-08T02:00:00Z")),"2026-12-07"));
test("week starts Monday",()=>assert.deepEqual(range("2026-12-09","Weekly"),["2026-12-07","2026-12-08","2026-12-09","2026-12-10","2026-12-11","2026-12-12","2026-12-13"]));
test("month and leap year boundaries",()=>{assert.equal(range("2028-02-15","Monthly").length,29);assert.equal(move("2026-12-31","Monthly",1),"2027-01-01")});
test("daily selection",()=>assert.deepEqual(range("2026-12-07","Daily"),["2026-12-07"]));
test("overnight assignment belongs to its Chicago start day",()=>{const data={shifts:[{shift_name:"Bravo Shift",start:"2026-12-08T00:00:00Z"}]};assert.equal(rosterFor(data,"Bravo","2026-12-07").length,1);assert.equal(rosterFor(data,"Alpha","2026-12-07").length,0)});
test("missing or incomplete data never certifies staffing",()=>{assert.equal(staffingStatus([]),"Data unavailable");assert.equal(staffingStatus([{}]),"Not certified")});
