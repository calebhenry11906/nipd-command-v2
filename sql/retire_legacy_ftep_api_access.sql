-- Staging: retire legacy FTEP API access without deleting data or functions.
do $$
declare f record;
begin
 for f in select n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) args from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('public','wf_secure') and left(p.proname,8)='wf_ftep_' and p.prokind='f'
 loop
 execute format('revoke all on function %I.%I(%s) from public,anon,authenticated,service_role',f.nspname,f.proname,f.args);
 end loop;
end $$;
