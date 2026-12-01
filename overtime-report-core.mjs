import {addDays} from "./staffing-board-core.mjs";
import {chicagoMidnight} from "./staffing-staging-adapter.mjs";
export const CATEGORIES={patrol:"Regular patrol",overtime:"Overtime",security_detail:"Security details",activated_on_call:"Activated on-call",training:"Training",division_assignment:"Additional division"};
export function workBounds(day){return {p_start:chicagoMidnight(day),p_end:chicagoMidnight(addDays(day,14))}}
export function workPayload(data){return data?.authoritative===false&&data?.activation_locked===true&&Array.isArray(data.employees)&&data.employees.every(r=>typeof r.employee_id==="string"&&typeof r.employee==="string"&&r.metrics&&[r.metrics.projected_hours,r.metrics.worked_hours,r.metrics.continuous_hours].every(n=>typeof n==="number"&&Number.isFinite(n)&&n>=0)&&typeof r.metrics.warning==="boolean"&&typeof r.metrics.blocked==="boolean"&&Array.isArray(r.acknowledgments))?data:null}
export function hourStatus(m){return m.blocked?"18-hour restriction":m.warning?"120-hour warning":"Within recorded thresholds"}
