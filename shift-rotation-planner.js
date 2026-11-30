/* Pure planning model only. Does not assign employees or create coverage requests. */
(function(factory){
 const api=factory();
 if(typeof module==="object"&&module.exports)module.exports=api;
 if(typeof window!=="undefined")window.NIPD_ROTATION_PLANNER=api;
})(function(){
 "use strict";
 const shifts=[
  {name:"Alpha",period:"Day · 05:45–17:45",group:"A"},
  {name:"Bravo",period:"Night · 17:45–05:45 next day",group:"A"},
  {name:"Charlie",period:"Day · 05:45–17:45",group:"B"},
  {name:"Delta",period:"Night · 17:45–05:45 next day",group:"B"}
 ];
 const oneDay=86400000;
 const parse=(value)=>{
  if(typeof value!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(value))return null;
  const ms=Date.parse(value+"T00:00:00Z");
  return Number.isFinite(ms)&&new Date(ms).toISOString().slice(0,10)===value?ms:null;
 };
 const iso=ms=>new Date(ms).toISOString().slice(0,10);
 const monday=day=>{
  const ms=parse(day);if(ms===null)return null;
  const dow=new Date(ms).getUTCDay();
  return iso(ms-((dow+6)%7)*oneDay);
 };
 const addDays=(day,n)=>{const ms=parse(day);return ms===null?null:iso(ms+n*oneDay)};
 const isWorking=(day,anchorMonday,group)=>{
  const ms=parse(day),anchor=parse(anchorMonday);
  if(ms===null||anchor===null||monday(anchorMonday)!==anchorMonday||!["A","B"].includes(group))return null;
  const difference=Math.floor((ms-anchor)/oneDay);
  const week=Math.floor(difference/7);
  const weekday=((difference%7)+7)%7;
  // A: week 0 off Mon/Tue, work Wed/Thu, off Fri/Sat/Sun.
  // A: week 1 work Mon/Tue, off Wed/Thu, work Fri/Sat/Sun.
  const aWorks=week%2===0?(weekday===2||weekday===3):(weekday===0||weekday===1||weekday>=4);
  return group==="A"?aWorks:!aWorks;
 };
 const rows=(startMonday,anchorMonday)=>{
  if(monday(startMonday)!==startMonday||monday(anchorMonday)!==anchorMonday)return [];
  return Array.from({length:14},(_,i)=>{
   const date=addDays(startMonday,i);
   return {date,day:["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"][i%7],
    shifts:shifts.map(s=>({...s,working:isWorking(date,anchorMonday,s.group)}))};
  });
 };
 return Object.freeze({shifts,parse,monday,addDays,isWorking,rows});
});
