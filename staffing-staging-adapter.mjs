import {range,addDays} from "./staffing-board-core.mjs";
// Convert Chicago midnight to UTC using Intl, independent of device time zone.
export function chicagoMidnight(day){
 const target=Date.parse(day+"T00:00:00Z");if(!Number.isFinite(target))throw Error("Invalid date");
 let t=target;const fmt=new Intl.DateTimeFormat("en-CA",{timeZone:"America/Chicago",year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",minute:"2-digit",second:"2-digit",hourCycle:"h23"});
 for(let i=0;i<3;i++){const p=Object.fromEntries(fmt.formatToParts(new Date(t)).map(x=>[x.type,x.value]));const local=Date.parse(p.year+"-"+p.month+"-"+p.day+"T"+p.hour+":"+p.minute+":"+p.second+"Z");t+=target-local;}
 return new Date(t).toISOString();
}
export function reportBounds(day,view){const days=range(day,view);return {p_from:chicagoMidnight(days[0]),p_to:chicagoMidnight(addDays(days.at(-1),1))}}
export function staffingPayload(data){return data?.authoritative===false&&data?.alerts_enabled===false&&Array.isArray(data.shifts)?data:null}
export function coveragePayload(data){return data?.activation_locked===true&&Array.isArray(data.mine)&&Array.isArray(data.review)&&Array.isArray(data.available)&&data.available.length===0?data:null}
export function intervalLines(record){
 const d=record?.diagnostics;if(!Array.isArray(d?.intervals))return [];
 const f=new Intl.DateTimeFormat("en-US",{timeZone:"America/Chicago",month:"short",day:"numeric",hour:"2-digit",minute:"2-digit",hourCycle:"h23"});
 return d.intervals.filter(x=>Number.isFinite(Date.parse(x.start))&&Number.isFinite(Date.parse(x.end))&&Date.parse(x.end)>Date.parse(x.start)&&[x.available,x.shortage,x.lieutenant_shortage,x.sergeant_shortage].every(n=>Number.isInteger(n)&&n>=0)).map(x=>f.format(new Date(x.start))+" – "+f.format(new Date(x.end))+" CT · "+x.available+" available · "+x.shortage+" missing · LT "+x.lieutenant_shortage+" · SGT "+x.sergeant_shortage);
}
