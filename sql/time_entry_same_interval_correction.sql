-- Preserve uniqueness within each review state while permitting an approved entry
-- and its independently reviewed pending correction to coexist.
create unique index time_entry_pending_exact on wf_secure.time_entry_requests(agency_id,employee_id,begins_at,ends_at,category) where status='pending';
create unique index time_entry_approved_exact on wf_secure.time_entry_requests(agency_id,employee_id,begins_at,ends_at,category) where status='approved';
drop index wf_secure.time_entry_active_exact;
