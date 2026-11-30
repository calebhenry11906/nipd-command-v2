// Read-only staffing foundation. Never infer coverage from an incomplete roster.
export const SHIFTS=["Alpha","Bravo","Charlie","Delta"];
export const ZONE="America/Chicago";
export function localDay(value=new Date()){
 const parts=new Intl.DateTimeFormat("en-US",{timeZone:ZONE,year:"numeric",month:"2-digit",day:"2-digit"}).formatToParts(value);
 const get=t=>parts.find(p=>p.type===t).value;
 return get("year")+"-"+get("month")+"-"+get("day");
}
const parse=d=>new Date(d+"T12:00:00Z");
const iso=d=>d.toISOString().slice(0,10);
export function addDays(d,n){const x=parse(d);x.setUTCDate(x.getUTCDate()+n);return iso(x)}
export function range(d,view){
 if(view==="Daily")return [d];
 const x=parse(d);
 if(view==="Weekly"){const start=addDays(d,-((x.getUTCDay()+6)%7));return Array.from({length:7},(_,i)=>addDays(start,i))}
 const first=d.slice(0,7)+"-01";const count=new Date(Date.UTC(x.getUTCFullYear(),x.getUTCMonth()+1,0)).getUTCDate();
 return Array.from({length:count},(_,i)=>addDays(first,i));
}
export function move(d,view,n){
 if(view!=="Monthly")return addDays(d,n*(view==="Weekly"?7:1));
 const x=parse(d);return iso(new Date(Date.UTC(x.getUTCFullYear(),x.getUTCMonth()+n,1)));
}
export function rosterFor(data,shift,day){
 return (Array.isArray(data?.shifts)?data.shifts:[]).filter(r=>{
  if(String(r.shift_name||"").replace(/\s+Shift$/i,"").toLowerCase()!==shift.toLowerCase())return false;
  const start=new Date(r.start);return Number.isFinite(+start)&&localDay(start)===day;
 });
}
export function staffingStatus(records){
 // Existing readiness RPC is explicitly uncertified. No shortage calculations yet.
 return records.length?"Not certified":"Data unavailable";
}
