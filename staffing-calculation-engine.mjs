// Pure interval engine. Input must be normalized by an authorized server adapter.
// Never use this module alone to certify operational staffing.
export function calculateStaffing(input) {
 const unknown=reason=>({certified:false,status:["Unverified"],reason});
 if(!input||input.complete!==true)return unknown("Incomplete source records");
 const time=v=>typeof v==="string"&&/(Z|[+-]\d\d:\d\d)$/.test(v)?Date.parse(v):NaN;
 const start=time(input.start),end=time(input.end),req=input.required;
 if(!Number.isFinite(start)||!Number.isFinite(end)||end<=start||!req||
 !["total","lieutenant","sergeant"].every(k=>Number.isSafeInteger(req[k])&&req[k]>=0)||
 req.total<req.lieutenant+req.sergeant)return unknown("Invalid shift or requirements");
 if(!Array.isArray(input.assignments)||!Array.isArray(input.absences))return unknown("Missing availability sources");
 const normalize=(rows,assignment)=>rows.map(r=>{
 const a=time(r.start),b=time(r.end);
 if(typeof r.employeeId!=="string"||!r.employeeId||!Number.isFinite(a)||!Number.isFinite(b)||b<=a||
 !["confirmed","pending","canceled"].includes(r.status)||
 (assignment&&(!Array.isArray(r.roles)||r.roles.some(x=>!["patrol","lieutenant","sergeant"].includes(x)))))throw Error("Invalid source record");
 return {...r,a,b};
 });
 let assignments,absences;
 try{assignments=normalize(input.assignments,true);absences=normalize(input.absences,false)}catch(e){return unknown(e.message)}
 const all=[...assignments,...absences].filter(r=>r.status!=="canceled"&&r.a<end&&r.b>start);
 const boundaries=[...new Set([start,end,...all.flatMap(r=>[Math.max(start,r.a),Math.min(end,r.b)])])].sort((a,b)=>a-b);
 const intervals=[];
 for(let i=1;i<boundaries.length;i++){
 const a=boundaries[i-1],b=boundaries[i],active=r=>r.a<b&&r.b>a;
 const absent=new Set(absences.filter(r=>r.status==="confirmed"&&active(r)).map(r=>r.employeeId));
 const people=new Map();
 for(const r of assignments.filter(r=>r.status==="confirmed"&&active(r)&&!absent.has(r.employeeId))){
 if(!r.roles.length)continue;
 if(people.has(r.employeeId)&&JSON.stringify([...people.get(r.employeeId)].sort())!==JSON.stringify([...r.roles].sort()))return unknown("Conflicting employee qualifications");
 people.set(r.employeeId,new Set(r.roles));
 }
 // Match distinct employees to required positions using augmenting paths.
 const slots=[...Array(req.lieutenant).fill("lieutenant"),...Array(req.sergeant).fill("sergeant"),...Array(req.total-req.lieutenant-req.sergeant).fill("patrol")];
 const matched=new Map();
 function fill(index,seen){
 for(const [id,roles] of people){if(seen.has(id)||!(slots[index]==="patrol"?roles.size>0:roles.has(slots[index])))continue;
 seen.add(id);if(!matched.has(id)||fill(matched.get(id),seen)){matched.set(id,index);return true}}
 return false;
 }
 slots.forEach((_,i)=>fill(i,new Set()));
 const filled=new Set(matched.values());
 const lieutenant=slots.filter((v,i)=>v==="lieutenant"&&!filled.has(i)).length;
 const sergeant=slots.filter((v,i)=>v==="sergeant"&&!filled.has(i)).length;
 const shortage=Math.max(0,req.total-people.size);
 const pending=new Set(assignments.filter(r=>r.status==="pending"&&active(r)&&!absent.has(r.employeeId)&&!people.has(r.employeeId)&&r.roles.length).map(r=>r.employeeId)).size;
 const pendingAbsences=new Set(absences.filter(r=>r.status==="pending"&&active(r)&&people.has(r.employeeId)).map(r=>r.employeeId)).size;
 intervals.push({start:new Date(a).toISOString(),end:new Date(b).toISOString(),hours:(b-a)/3600000,available:people.size,shortage,lieutenant,sergeant,qualifiedShortage:slots.length-filled.size,pending,pendingAbsences});
 }
 const hours=k=>intervals.reduce((sum,r)=>sum+r[k]*r.hours,0);
 const status=[];
 if(intervals.some(r=>r.shortage))status.push("Understaffed");
 if(intervals.some(r=>r.lieutenant||r.sergeant))status.push("Supervisory shortage");
 if(intervals.some(r=>r.pending))status.push("Pending coverage");
 if(intervals.some(r=>r.pendingAbsences))status.push("Potential staffing impact");
 if(!intervals.some(r=>r.qualifiedShortage))status.unshift(intervals.every(r=>r.available>req.total)?"Above minimum":"Fully staffed");
 return {certified:false,calculationValid:true,intervals,status,minimumAvailable:Math.min(...intervals.map(r=>r.available)),maximumShortage:Math.max(...intervals.map(r=>r.shortage)),coverageHours:hours("shortage"),lieutenantHours:hours("lieutenant"),sergeantHours:hours("sergeant"),qualifiedCoverageHours:hours("qualifiedShortage")};
}
