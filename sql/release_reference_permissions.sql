-- Candidate reference-data seed, not a production authorization.
-- Contains only generic roles and permissions, never accounts, appointments, agencies or identifiers.
-- Empty catalogs may be initialized; existing exact catalogs are a no-op; any drift aborts.
DO $seed$
DECLARE catalog_expected jsonb; role_expected jsonb; catalog_actual jsonb; role_actual jsonb;
BEGIN
 LOCK TABLE public.wf_permission_catalog,public.wf_role_permissions IN SHARE ROW EXCLUSIVE MODE;
 SELECT jsonb_agg(to_jsonb(v) ORDER BY v.permission_key) INTO catalog_expected FROM (VALUES
('accounts.manage','','agency'),
('audit.read','','division'),
('contacts.read_restricted','','assigned'),
('coverage.approve','','assigned'),
('detail.transfer','','own'),
('directory.read_basic','','agency'),
('leave.approve_final','','assigned'),
('leave.approve_first','','assigned'),
('leave.submit_own','','own'),
('permissions.manage','','agency'),
('schedule.read_own','','own'),
('shift.approve','','assigned'),
('shift.transfer','','own'),
('staffing.read_assigned','','shift'),
('staffing.read_department','','agency')
 ) v(permission_key,description,default_scope);
 SELECT jsonb_agg(to_jsonb(v) ORDER BY v.role_name,v.permission_key) INTO role_expected FROM (VALUES
('Captain','audit.read','division'),
('Captain','contacts.read_restricted','assigned'),
('Captain','coverage.approve','assigned'),
('Captain','detail.transfer','own'),
('Captain','directory.read_basic','agency'),
('Captain','leave.approve_final','assigned'),
('Captain','leave.approve_first','assigned'),
('Captain','leave.submit_own','own'),
('Captain','schedule.read_own','own'),
('Captain','shift.approve','assigned'),
('Captain','shift.transfer','own'),
('Captain','staffing.read_assigned','shift'),
('Captain','staffing.read_department','agency'),
('Chief','audit.read','division'),
('Chief','contacts.read_restricted','assigned'),
('Chief','coverage.approve','assigned'),
('Chief','detail.transfer','own'),
('Chief','directory.read_basic','agency'),
('Chief','leave.approve_final','assigned'),
('Chief','leave.approve_first','assigned'),
('Chief','leave.submit_own','own'),
('Chief','schedule.read_own','own'),
('Chief','shift.approve','assigned'),
('Chief','shift.transfer','own'),
('Chief','staffing.read_assigned','shift'),
('Chief','staffing.read_department','agency'),
('Civilian','directory.read_basic','agency'),
('Civilian','leave.submit_own','own'),
('Civilian','schedule.read_own','own'),
('Corporal','detail.transfer','own'),
('Corporal','directory.read_basic','agency'),
('Corporal','leave.submit_own','own'),
('Corporal','schedule.read_own','own'),
('Corporal','shift.transfer','own'),
('Corporal','staffing.read_assigned','shift'),
('Lieutenant','audit.read','division'),
('Lieutenant','contacts.read_restricted','assigned'),
('Lieutenant','coverage.approve','assigned'),
('Lieutenant','detail.transfer','own'),
('Lieutenant','directory.read_basic','agency'),
('Lieutenant','leave.approve_final','assigned'),
('Lieutenant','leave.approve_first','assigned'),
('Lieutenant','leave.submit_own','own'),
('Lieutenant','schedule.read_own','own'),
('Lieutenant','shift.approve','assigned'),
('Lieutenant','shift.transfer','own'),
('Lieutenant','staffing.read_assigned','shift'),
('Officer','detail.transfer','own'),
('Officer','directory.read_basic','agency'),
('Officer','leave.submit_own','own'),
('Officer','schedule.read_own','own'),
('Officer','shift.transfer','own'),
('Sergeant','contacts.read_restricted','assigned'),
('Sergeant','coverage.approve','assigned'),
('Sergeant','detail.transfer','own'),
('Sergeant','directory.read_basic','agency'),
('Sergeant','leave.approve_first','assigned'),
('Sergeant','leave.submit_own','own'),
('Sergeant','schedule.read_own','own'),
('Sergeant','shift.approve','assigned'),
('Sergeant','shift.transfer','own'),
('Sergeant','staffing.read_assigned','shift'),
('System Admin','accounts.manage','agency'),
('System Admin','audit.read','agency'),
('System Admin','directory.read_basic','agency'),
('System Admin','permissions.manage','agency'),
('System Admin','schedule.read_own','agency')
 ) v(role_name,permission_key,max_scope);
 SELECT coalesce(jsonb_agg(to_jsonb(v) ORDER BY permission_key),'[]'::jsonb) INTO catalog_actual FROM (SELECT permission_key,description,default_scope FROM public.wf_permission_catalog) v;
 SELECT coalesce(jsonb_agg(to_jsonb(v) ORDER BY role_name,permission_key),'[]'::jsonb) INTO role_actual FROM (SELECT role_name,permission_key,max_scope FROM public.wf_role_permissions) v;
 IF catalog_actual=catalog_expected AND role_actual=role_expected THEN RETURN; END IF;
 IF catalog_actual<>'[]'::jsonb OR role_actual<>'[]'::jsonb THEN RAISE EXCEPTION 'Existing reference permissions differ; independent reconciliation required' USING ERRCODE='42501'; END IF;
 INSERT INTO public.wf_permission_catalog(permission_key,description,default_scope) SELECT permission_key,description,default_scope FROM jsonb_to_recordset(catalog_expected) AS v(permission_key text,description text,default_scope text);
 INSERT INTO public.wf_role_permissions(role_name,permission_key,max_scope) SELECT role_name,permission_key,max_scope FROM jsonb_to_recordset(role_expected) AS v(role_name text,permission_key text,max_scope text);
END $seed$;
