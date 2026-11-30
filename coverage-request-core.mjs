// Pure domain logic, not an authorization boundary or persistence layer.
// Only a protected transactional server adapter may construct actor/checks.
const require=(ok,msg)=>{if(!ok)throw new Error(msg)};
const shifts=["Alpha","Bravo","Charlie","Delta"];
const roles=["patrol","lieutenant","sergeant"];
const validTime=v=>typeof v==="string"&&/(Z|[+-]\d\d:\d\d)$/.test(v)&&Number.isFinite(Date.parse(v));
const authorized=(a,permission,shift)=>a?.active===true&&a?.assurance==="aal2"&&a.permissions?.includes(permission)&&a.shifts?.includes(shift);
const remaining=r=>r.positions-r.volunteers.filter(v=>v.status==="confirmed").length;
export function createCoverage(input,actor){
 require(authorized(actor,"coverage.create",input.shift),"Unauthorized");
 require(shifts.includes(input.shift)&&roles.includes(input.role),"Invalid shift or role");
 require(validTime(input.start)&&validTime(input.end)&&Date.parse(input.end)>Date.parse(input.start),"Invalid interval");
 require(Number.isSafeInteger(input.positions)&&input.positions>0&&input.positions<=50,"Invalid positions");
 require(typeof input.id==="string"&&input.id&&typeof actor.id==="string"&&actor.id,"Missing identifier");
 return {id:input.id,shift:input.shift,role:input.role,start:input.start,end:input.end,positions:input.positions,status:"open",volunteers:[],createdBy:actor.id,version:0};
}
export function changeCoverage(record,command,actor,checks={}){
 require(actor?.active===true&&actor.assurance==="aal2"&&typeof actor.id==="string"&&actor.id,"Unauthorized");
 require(command.version===record.version,"Stale request");
 const r=structuredClone(record),v=r.volunteers.find(x=>x.employeeId===command.employeeId);
 const action=command.action;
 const eligible=()=>{require(checks.verified===true&&checks.eligible===true&&checks.conflict===false&&Number.isFinite(checks.continuousHours)&&checks.continuousHours>=0&&checks.continuousHours<=18&&Number.isFinite(checks.periodHours)&&checks.periodHours>=0,"Eligibility not verified or restriction violated")};
 if(action==="volunteer"){
 require(r.status==="open"&&remaining(r)>0,"No vacancy");
 require(command.employeeId===actor.id&&actor.permissions?.includes("coverage.volunteer")&&!v,"Invalid volunteer");
 eligible();require(shifts.includes(checks.homeShift),"Unknown releasing shift");
 r.volunteers.push({employeeId:actor.id,homeShift:checks.homeShift,status:"releasing",approvals:[]});
 }else if(action==="withdraw"){
 require(v&&v.employeeId===actor.id&&["releasing","receiving"].includes(v.status),"Invalid withdrawal");v.status="withdrawn";
 }else if(action==="approve"||action==="deny"){
 require(r.status==="open"&&v&&["releasing","receiving"].includes(v.status),"Invalid decision");
 require(v.employeeId!==actor.id,"Self approval prohibited");
 const releasing=v.status==="releasing";
 require(authorized(actor,releasing?"coverage.approve.releasing":"coverage.approve.receiving",releasing?v.homeShift:r.shift),"Unauthorized decision");
 if(action==="deny"){require(typeof command.reason==="string"&&command.reason.trim().length>=4,"Reason required");v.status="denied";}
 else{
 eligible();require(checks.homeShift===v.homeShift,"Releasing shift changed");
 if(checks.periodHours>120)require(typeof command.warningReason==="string"&&command.warningReason.trim().length>=4,"Overtime acknowledgment required");
 if(!releasing){require(remaining(r)>0,"No vacancy");require(v.approvals.every(p=>p.actorId!==actor.id),"Distinct supervisors required");}
 v.approvals.push({actorId:actor.id,stage:v.status,warningReason:checks.periodHours>120?command.warningReason:null});
 v.status=releasing?"receiving":"confirmed";
 }
 }else if(action==="cancelAssignment"){
 require(authorized(actor,"coverage.cancel",r.shift)&&v?.status==="confirmed","Unauthorized cancellation");
 require(typeof command.reason==="string"&&command.reason.trim().length>=4,"Reason required");v.status="canceled";
 }else if(action==="cancelRequest"){
 require(authorized(actor,"coverage.cancel",r.shift)&&r.status==="open"&&remaining(r)===r.positions,"Resolve confirmed assignments first");
 require(typeof command.reason==="string"&&command.reason.trim().length>=4,"Reason required");r.status="canceled";
 for(const x of r.volunteers)if(["releasing","receiving"].includes(x.status))x.status="canceled";
 }else throw new Error("Unknown action");
 r.version++;
 return {record:r,remaining: r.status==="open"?remaining(r):0,event:{requestId:r.id,action,actorId:actor.id,employeeId:command.employeeId??null,reason:command.reason??null,version:r.version}};
}
