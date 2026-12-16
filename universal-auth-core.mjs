export const MIN_PASSWORD=8;
export function normalizeEmail(value){return String(value??"").trim().toLowerCase()}
export function validEmail(value){return /^[^\s@]+@(?:newiberiapolice\.com|example\.invalid)$/.test(normalizeEmail(value))}
export function validPassword(value){return typeof value==="string"&&Array.from(value).length>=MIN_PASSWORD&&new TextEncoder().encode(value).length<=72}
export function recoveryLink(origin,path){const url=new URL("leave-secure.html",origin+path);url.searchParams.set("recovery","1");return url.href}
export function assuranceReady(value){return value?.currentLevel==="aal2"}
export const RESET_NOTICE="If the registered account is eligible, the password reset request has been accepted. Delivery is not confirmed. Check spam or quarantine and open the link in the same browser used to request it. If no email arrives, contact your administrator.";
