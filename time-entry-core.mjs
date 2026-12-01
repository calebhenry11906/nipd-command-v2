import {CATEGORIES} from "./overtime-report-core.mjs";
export function timeEntryPayload(d){return d?.activation_locked===true&&typeof d.actor==="string"&&Array.isArray(d.mine)&&Array.isArray(d.review)?d:null}
export function validateEntry(v,now=Date.now()){const a=Date.parse(v.start),b=Date.parse(v.end);return Object.hasOwn(CATEGORIES,v.category)&&Number.isFinite(a)&&Number.isFinite(b)&&b>a&&b<=now&&b-a<=172800000&&typeof v.reason==="string"&&v.reason.trim().length>=4&&v.reason.trim().length<=500&&typeof v.employee==="string"&&v.employee.length>0}
