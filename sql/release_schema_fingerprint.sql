-- Read-only structural inventory. Never selects employee records, credentials or migration payloads.
SET search_path TO pg_catalog;
WITH rels AS (
 SELECT c.*,n.nspname AS schema_name FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname IN ('public','wf_secure') AND c.relkind IN ('r','p','v','m','S','f')
), objects AS (
 SELECT 'relation' AS kind,format('%I.%I',schema_name,relname) AS object_name,
 jsonb_build_object('kind',relkind,'owner',pg_get_userbyid(relowner),'rls',relrowsecurity,'force_rls',relforcerowsecurity,'persistence',relpersistence,'acl',coalesce(relacl::text,'default'),'options',reloptions) AS definition FROM rels
 UNION ALL SELECT 'column',format('%I.%I.%I',r.schema_name,r.relname,a.attname),jsonb_build_object('position',a.attnum,'type',format_type(a.atttypid,a.atttypmod),'not_null',a.attnotnull,'identity',a.attidentity,'generated',a.attgenerated,'default',pg_get_expr(d.adbin,d.adrelid),'acl',a.attacl::text,'collation',a.attcollation::regcollation::text)
 FROM rels r JOIN pg_attribute a ON a.attrelid=r.oid AND a.attnum>0 AND NOT a.attisdropped LEFT JOIN pg_attrdef d ON d.adrelid=r.oid AND d.adnum=a.attnum
 UNION ALL SELECT 'constraint',format('%I.%I.%I',r.schema_name,r.relname,c.conname),jsonb_build_object('definition',pg_get_constraintdef(c.oid),'validated',c.convalidated,'deferrable',c.condeferrable,'deferred',c.condeferred) FROM rels r JOIN pg_constraint c ON c.conrelid=r.oid
 UNION ALL SELECT 'index',format('%I.%I',r.schema_name,i.relname),jsonb_build_object('definition',pg_get_indexdef(i.oid),'valid',x.indisvalid,'ready',x.indisready) FROM rels r JOIN pg_index x ON x.indrelid=r.oid JOIN pg_class i ON i.oid=x.indexrelid
 UNION ALL SELECT 'routine',format('%I.%I(%s)',n.nspname,p.proname,pg_get_function_identity_arguments(p.oid)),jsonb_build_object('definition',pg_get_functiondef(p.oid),'owner',pg_get_userbyid(p.proowner),'acl',coalesce(p.proacl::text,'default'),'anon',has_function_privilege('anon',p.oid,'execute'),'authenticated',has_function_privilege('authenticated',p.oid,'execute')) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','wf_secure') AND p.prokind IN ('f','p','w')
 UNION ALL SELECT 'trigger',format('%I.%I.%I',r.schema_name,r.relname,t.tgname),jsonb_build_object('definition',pg_get_triggerdef(t.oid),'enabled',t.tgenabled) FROM rels r JOIN pg_trigger t ON t.tgrelid=r.oid WHERE NOT t.tgisinternal
 UNION ALL SELECT 'policy',format('%I.%I.%I',schemaname,tablename,policyname),to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','wf_secure')
 UNION ALL SELECT 'sequence',format('%I.%I',r.schema_name,r.relname),jsonb_build_object('type',format_type(s.seqtypid,null),'start',s.seqstart,'increment',s.seqincrement,'max',s.seqmax,'min',s.seqmin,'cache',s.seqcache,'cycle',s.seqcycle,'owned_by',(SELECT format('%I.%I.%I',ns.nspname,c.relname,a.attname) FROM pg_depend d JOIN pg_class c ON c.oid=d.refobjid JOIN pg_namespace ns ON ns.oid=c.relnamespace JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum=d.refobjsubid WHERE d.classid='pg_class'::regclass AND d.objid=r.oid AND d.refclassid='pg_class'::regclass AND d.deptype IN ('a','i') LIMIT 1)) FROM rels r JOIN pg_sequence s ON s.seqrelid=r.oid
 UNION ALL SELECT 'schema',nspname,jsonb_build_object('owner',pg_get_userbyid(nspowner),'acl',coalesce(nspacl::text,'default')) FROM pg_namespace WHERE nspname IN ('public','wf_secure')
 UNION ALL SELECT 'extension',e.extname,jsonb_build_object('version',e.extversion,'schema',n.nspname) FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace
 UNION ALL SELECT 'default_acl',format('%s:%s:%s',pg_get_userbyid(d.defaclrole),coalesce(n.nspname,'global'),d.defaclobjtype),jsonb_build_object('acl',d.defaclacl::text) FROM pg_default_acl d LEFT JOIN pg_namespace n ON n.oid=d.defaclnamespace WHERE d.defaclnamespace=0 OR n.nspname IN ('public','wf_secure')
), fingerprints AS (
 SELECT kind,object_name,encode(sha256(convert_to(definition::text,'UTF8')),'hex') AS sha256 FROM objects
), grouped AS (
 SELECT kind,count(*)::int AS object_count,encode(sha256(convert_to(string_agg(object_name||':'||sha256,E'\n' ORDER BY object_name),'UTF8')),'hex') AS digest FROM fingerprints GROUP BY kind
)
SELECT kind,object_count,digest FROM grouped ORDER BY kind;
