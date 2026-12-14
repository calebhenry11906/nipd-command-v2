# Original department-wide launch checklist — technical verification and operational certification

December 7, 2026. Feature freeze. Staging only. Denominator: 87. COMPLETE AND VERIFIED means the named technical requirement has repeatable staging evidence within the explicitly stated scope; it does not certify actual employee login, a real roster, browser acceptance, or operational launch. Verified technical requirements: 21/87 (24.1%). Operational certification: 0/87 formally signed off. Do not activate any uncertified workflows.

## 1. Authentication and Account Security

- BLOCKED — EXTERNAL ACCESS REQUIRED — Resolve password recovery email delivery through Resend.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Verify department email and password login.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Verify minimum eight-character password enforcement on the server.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Verify passkey registration and authentication.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Verify single-use, 30-minute password recovery links.
- IMPLEMENTED — TESTING REQUIRED — Verify session revocation after password changes.
- IMPLEMENTED — TESTING REQUIRED — Verify suspended and terminated employee access restrictions.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Confirm public registration is disabled.
- BLOCKED — USER ASSISTANCE REQUIRED — Test login on Android, iPhone and desktop computers.

## 2. Employee Accounts and Directory

- BLOCKED — USER ASSISTANCE REQUIRED — Finalize the official department employee roster.
- BLOCKED — USER ASSISTANCE REQUIRED — Verify employee names, ranks and divisions.
- BLOCKED — USER ASSISTANCE REQUIRED — Verify registered department email addresses.
- BLOCKED — USER ASSISTANCE REQUIRED — Confirm all shift assignments.
- BLOCKED — USER ASSISTANCE REQUIRED — Confirm supervisory relationships and chain of command.
- BLOCKED — USER ASSISTANCE REQUIRED — Establish authorized website administrators.
- BLOCKED — USER ASSISTANCE REQUIRED — Create and securely distribute employee accounts.
- COMPLETE AND VERIFIED — Verify employee contact information access restrictions. **Technical scope:** Fictional self/peer/supervisor and Communications access tests; explicit operational reason, minimized disclosure and audit. Actual signed-session/device acceptance remains pending.

## 3. Permissions and Authorization

- BLOCKED — EXTERNAL ACCESS REQUIRED — Complete the eight fictional authentication test accounts.
- IMPLEMENTED — TESTING REQUIRED — Test Officer, Corporal, Sergeant, Lieutenant, Captain and Chief permissions.
- IMPLEMENTED — TESTING REQUIRED — Test System Administrator permissions separately from rank.
- IMPLEMENTED — TESTING REQUIRED — Verify unauthorized approval attempts are rejected.
- IMPLEMENTED — TESTING REQUIRED — Verify employees cannot approve their own requests.
- IMPLEMENTED — TESTING REQUIRED — Verify cross-agency access is denied.
- COMPLETE AND VERIFIED — Verify restricted personnel information remains protected. **Technical scope:** Fictional unauthorized read/edit denial, authorized supervisor edit, inactive-agency denial and prior agency-isolation tests; full signed-session and delegated-role acceptance still pending.

## 4. Patrol Scheduling and Staffing

- BLOCKED — USER ASSISTANCE REQUIRED — Confirm Alpha, Bravo, Charlie and Delta rosters.
- BLOCKED — USER ASSISTANCE REQUIRED — Certify the official two-week patrol rotation.
- BLOCKED — USER ASSISTANCE REQUIRED — Confirm eight-week rotation dates and day/night changes.
- COMPLETE AND VERIFIED — Verify automatic schedule generation. **Technical scope:** Synthetic command draft creation, 14/56-day rotation and invalid-anchor tests; official roster and rotation pending.
- BLOCKED — USER ASSISTANCE REQUIRED — Establish acting supervisor assignments.
- COMPLETE AND VERIFIED — Verify minimum staffing of five qualified personnel. **Technical scope:** Full five-person and duplicate-count calculation assertions; no operational roster certification.
- COMPLETE AND VERIFIED — Verify manpower and supervisory shortage calculations. **Technical scope:** Empty/partial shifts, qualified supervisory gaps and approved leave integration assertions.
- IMPLEMENTED — TESTING REQUIRED — Test daily, weekly and monthly calendars.
- BLOCKED — USER ASSISTANCE REQUIRED — Approve and publish the initial master schedule.

## 5. Vacation and Training

- BLOCKED — USER ASSISTANCE REQUIRED — Enter existing approved vacation and training dates.
- COMPLETE AND VERIFIED — Verify employee leave submission. **Technical scope:** Simulated authenticated claims, fictional vacation and training records; pending status and overlap denial verified.
- COMPLETE AND VERIFIED — Verify Sergeant first-level approval. **Technical scope:** Assigned Sergeant positive and unauthorized/null/inactive-agency negative assertions.
- COMPLETE AND VERIFIED — Verify Lieutenant final approval. **Technical scope:** Independent assigned Lieutenant approved; absence, audit and outbox persisted inside rollback transaction.
- COMPLETE AND VERIFIED — Verify denial and cancellation workflows. **Technical scope:** Fictional denial, owner cancellation and inactive-agency cancellation rejection.
- COMPLETE AND VERIFIED — Verify approved absences automatically affect staffing. **Technical scope:** Actual staging staffing RPC: pending leave 3 available/24 coverage hours, approved leave 2 available/36 hours; nonauthoritative flags preserved.

## 6. Shift Coverage and Transfers

- IMPLEMENTED — TESTING REQUIRED — Verify employees can request shift coverage.
- IMPLEMENTED — TESTING REQUIRED — Verify employees can volunteer for available shifts.
- IMPLEMENTED — TESTING REQUIRED — Test releasing and receiving supervisor approvals.
- IMPLEMENTED — TESTING REQUIRED — Prevent duplicate and overlapping assignments.
- IMPLEMENTED — TESTING REQUIRED — Verify confirmed coverage updates staffing automatically.
- IMPLEMENTED — TESTING REQUIRED — Test coverage notifications.
- BLOCKED — USER ASSISTANCE REQUIRED — Certify and unlock operational coverage.

## 7. Security Details and On-Call

- BLOCKED — USER ASSISTANCE REQUIRED — Enter official security detail schedules and requirements.
- IMPLEMENTED — TESTING REQUIRED — Verify security detail release and pickup workflows.
- IMPLEMENTED — TESTING REQUIRED — Verify supervisor approval requirements.
- IMPLEMENTED — TESTING REQUIRED — Confirm original employee responsibility until transfer approval.
- COMPLETE AND VERIFIED — Verify one on-call assignment per day. **Technical scope:** Staging patrol draft primary key (draft_id, work_date) and repeated command-authorized assignment verified one record per draft date; this does not certify an operational roster, concurrent publication, or actual on-call activation.
- IMPLEMENTED — TESTING REQUIRED — Verify activated on-call hours are recorded.
- IMPLEMENTED — TESTING REQUIRED — Verify conflicts with patrol schedules, vacation and training.

## 8. Overtime and Time Management

- COMPLETE AND VERIFIED — Verify regular patrol hours. **Technical scope:** Staging RPC integration verified scheduled patrol, approved partial leave, worked intervals, and union deduplication; actual operational records remain uncertified.
- COMPLETE AND VERIFIED — Verify overtime and security detail hours. **Technical scope:** Staging RPC verified overtime ledger and assigned detail hours, distinction between actual and projected, and browser report presentation; detail transfer remains locked.
- COMPLETE AND VERIFIED — Verify hours worked for other divisions. **Technical scope:** Fictional division-assignment worked ledger intervals included in actual/projected totals and printable category display.
- COMPLETE AND VERIFIED — Verify training and activated on-call hours. **Technical scope:** Fictional worked training and activated-on-call ledger intervals included in totals and printable category display; actual on-call activation and timekeeping acceptance remain separate.
- COMPLETE AND VERIFIED — Test employee time submissions and supervisory approvals. **Technical scope:** Rollback time-entry suite verified original submission and independent approval; signed-JWT acceptance pending.
- COMPLETE AND VERIFIED — Test historical time corrections. **Technical scope:** Six rollback assertions including same-interval correction, duplicate prevention and ledger supersession.
- COMPLETE AND VERIFIED — Verify 120-hour warnings within a two-week period. **Technical scope:** Staging work-hour metrics exact 120 without warning and over 120 with warning; report browser acceptance pending.
- COMPLETE AND VERIFIED — Verify the 18-hour continuous-work restriction. **Technical scope:** Staging coverage eligibility and work-hour calculation tests permit exactly 18 continuous hours and reject longer intervals, including adjacent patrol/training/on-call records and recorded cross-agency work; approved patrol absences are reconciled. Actual assignment finalization, other locked transfer routes, operational certification and signed-session acceptance remain pending.
- COMPLETE AND VERIFIED — Verify printable employee work-hour reports. **Technical scope:** Staging RPC report plus desktop/mobile-sized Chromium tests of selected employee print isolation, six categories, totals, non-payroll certification and cleanup; OS print dialog and physical printer acceptance pending.

## 9. Equipment, Policies and Employee Resources

- IN PROGRESS — Finalize equipment request and issuance workflows.
- BLOCKED — USER ASSISTANCE REQUIRED — Upload approved department policies and directives.
- IMPLEMENTED — TESTING REQUIRED — Verify required policy acknowledgments.
- BLOCKED — USER ASSISTANCE REQUIRED — Configure department daily links.
- IMPLEMENTED — TESTING REQUIRED — Verify My Requests displays accurate approval statuses.
- IMPLEMENTED — TESTING REQUIRED — Remove remaining accessible legacy Field Training interfaces.

## 10. Website Readiness and Data Protection

- IN PROGRESS — Remove demonstration data from operational interfaces.
- IN PROGRESS — Remove simulated approval buttons and role-selection controls.
- BLOCKED — USER ASSISTANCE REQUIRED — Verify mobile navigation and desktop compatibility.
- IN PROGRESS — Verify all website pages use the correct authentication system.
- IMPLEMENTED — TESTING REQUIRED — Verify encryption in transit and at rest.
- IMPLEMENTED — TESTING REQUIRED — Verify database access restrictions and audit logging.
- IN PROGRESS — Review outstanding security findings.
- BLOCKED — EXTERNAL ACCESS REQUIRED — Establish database backup and recovery procedures.
- IMPLEMENTED — TESTING REQUIRED — Confirm the application remains separate from CAD, RMS and CJI systems.

## 11. Department Implementation

- BLOCKED — USER ASSISTANCE REQUIRED — Obtain Chief of Police authorization.
- BLOCKED — USER ASSISTANCE REQUIRED — Obtain department IT and security approval.
- BLOCKED — USER ASSISTANCE REQUIRED — Establish website usage and account management policies.
- BLOCKED — USER ASSISTANCE REQUIRED — Designate technical support personnel.
- COMPLETE AND VERIFIED — Prepare employee login instructions. **Technical scope:** Staging employee and supervisor reference committed; not an approved operational distribution.
- BLOCKED — USER ASSISTANCE REQUIRED — Conduct a limited patrol-shift pilot.
- NOT STARTED — Correct issues discovered during the pilot.
- BLOCKED — USER ASSISTANCE REQUIRED — Train supervisors on approval workflows.
- BLOCKED — USER ASSISTANCE REQUIRED — Authorize production deployment.
- BLOCKED — USER ASSISTANCE REQUIRED — Distribute the official website link department-wide.

## Session evidence
- CI 47407076337, 47407667068, 47407839823 successful.
- 65/65 ordinary workforce tables RLS enabled; no anonymous executable privileged functions; no authenticated legacy privileged FTEP functions.
- Synthetic SQL auth/role tests: 61 assertions; time correction: 6 assertions. No persistent test records.
- Dashboard FTEP entry removed; repository legacy assets remain, so operational removal is not fully certified.
- Time correction uniqueness migration applied to staging only.
- Security review: 49 authenticated security-definer findings, leaked password protection disabled. Legacy shift/detail transfers require eligibility and policy reconciliation review, including auto-approval of details versus checklist supervisor approval requirement; do not change policy by inference.
- Hosted Auth and Resend settings, actual fictional accounts, controlled email delivery, physical passkeys, authoritative roster/rotation and departmental approvals remain blocked.


## Integration and stabilization evidence — December 4, 2026
- Prior SQL assertions: 61 auth/role isolation + 6 time correction + 11 calculation boundaries. Current leave workflow suite: 21 assertions (replaces earlier 10 and 16 count). Planning integration: 18 assertions. Distinct total: 117. SQL simulated JWT claims are not signed JWT or device tests. All fictional records were rolled back; calculation tests are read-only.
- Leave/shift fail-closed decision migration: 8dca9099e1a65a584f8492fe5ef10f4cd2a5bfbc. Expanded leave/staffing/My Requests suite: a0c9b7d142decec39d255b7154261b4ae2ae89ff.
- Master snapshot and resource agency guards: 9a229fc40fcb038b1d03c2b3b838e62c7204d9a5. Planning test: 2a7b13eeef31af451b2c3a13b513d88dd2618879; first run used an incorrect overnight fixture; corrected run passed 18 assertions. Coverage gate still rejects activation.
- Locked 5 uncertified legacy transfer RPCs: b191494e51876e0e19371bccd0becfb7f0ac277d. Verified no anon or authenticated execute access to these 5 functions. This is a staging safety decision; release/pickup approval policy and eligibility remain unresolved; no data deleted.
- Dashboard demo roles, counts, requests and simulated equipment/security/timesheet entry points disabled: 41336768a9fbfb0957bd28d5cf9381985b6b4fea. Legacy demo assets retained in repository; no browser demo data erased. Policy preview retired, protected library preserved: 3e97fbafbacbba512ea1f9a24e7a11d828ff2b44. Legacy roster and leave render hooks no longer render demo data. Directory attendance/timesheet/personnel edit controls disabled: e95796f6d2f6a0ab1036c8790b4d782652ba88ad.
- Protected read clearing and stale-response checks: policy 3ae28feb, requests b135b5e, profiles 82b7ad1, directory e63570f, leave 42b9204. Six mock/runtime and static UI regressions plus syntax checks added: 119186b, 21c5b55. GitHub CI 47414146149 succeeded on a0c9b7d; staging preview dpl_Acv59EQYaRBEnbZwZEggfPZ4cepi READY for exact same SHA. No production deployment.
- Current security catalog: 65/65 ordinary tables RLS; 0 anonymous executable security-definer functions; public authenticated security-definer count decreased from 49 to 44. All remaining public privileged endpoints had a direct assurance guard or delegated guard on initial source scan (time_entry_board delegates to work_hours_report); this is not a full per-endpoint authorization certification. Leaked-password protection warning remains. RLS without direct policies is deliberate for RPC-only tables; do not grant direct access to silence advisors.
- Policy library empty/agency-isolation tests passed, but no protected acknowledgment mutation was found. Equipment issuance remains an incomplete browser prototype, disabled from operational navigation. My Requests verified leave state and owner filtering, but newer coverage/time-entry integration and browser verification remain. Do not call any of those whole requirements complete.
- Independent remaining work: real RPC workflow and concurrency tests for transfers/coverage eligibility while locked; all remaining privileged endpoint scopes, admin lifecycle/private contacts and policy library populated access tests; complete protected equipment and policy acknowledgment implementation only against existing approved requirements; full desktop/mobile browser smoke and signed JWT tests; employee/supervisor/admin documentation; review backup, encryption and actual hosted Auth settings. Official roster, rotation, approval policy and launch authorization are external blockers. No operational launch certification is inferred from test counts.



## Additional resource security, cleanup and regression evidence
- Resource security migration f5ae47c84783068fbf86414aca3e16696de2a1fd; 22/22 rollback assertions in tests/staging-resource-security.sql (bea056a539572184fb57b115c16dbdc3b384cebd). Fictional policy assignment visibility, contact isolation, supervisor edit, dispatch reason/minimal disclosure/audit, admin and inactive-agency guards. Actual signed sessions, policy signing and real file acceptance are not certified.
- Final distinct database assertion count: **139 passed** (61 auth/role + 6 correction + 11 calculation + 21 leave + 18 planning + 22 resources); 51 added since 88 baseline. Prior regression suites rerun successfully. One planning fixture initially failed and was corrected. Verified zero residual synthetic agencies.
- Four staging migrations in this integration pass: fail_closed_leave_shift_decisions, master_snapshot_and_resource_agency_guards, lock_uncertified_legacy_transfer_routes, private_personnel_and_admin_fail_closed. No production writes or workflow activation.
- Further demo retirement: f2f0b195, 93572c9c, 1361d2b6, 338a656e. Legacy files still exist; no historical record deletion. Admin UI cache invalidation: 23b3e254, fbfcfe83, 5def8e31.
- Unit CI run 47415151928 job 145328770169: 92/92 tests passed, zero failures, syntax checks successful. Browser job 145328770877 initially failed installing pinned Playwright on Ubuntu 26.04, before executing browser assertions. Corrected runner to Ubuntu 24.04 in 3bf3de9f. CI 47415723444 succeeded: unit job 145330786424 recorded 92 tests passed, zero failed; browser job 145330785881 recorded PASS for desktop and mobile-sized dashboard navigation and unauthenticated module locks. Exact tested code SHA ec77b645c27ac9960dc734bf16d36f461e47720b. Mocked browser tests are not real device or authenticated session tests.
- Employee/supervisor staging reference: docs/staging-employee-supervisor-guide.md, ec77b645c27ac9960dc734bf16d36f461e47720b. Staging preview dpl_3cLfXyTVCzzF6xR1SLoyrCWYYsid READY for that exact commit. Preview is not operational acceptance.
- Latest database advisor review: 65 RPC-only tables with RLS and no direct policies (INFO); 44 authenticated executable security-definer functions (WARN); 1 leaked-password protection warning. No anonymous privileged execution verified in catalog. Full per-endpoint and hosted security review still pending.
- Remaining technical work: test protected coverage/transfer eligibility and concurrency without enabling operational routes; reconcile approved transfer policy; complete protected equipment and policy acknowledgment requirements; finish My Requests integration and report verification; assess remaining privileged RPC scopes and admin lifecycle; authenticated browser and physical-device/signed-auth acceptance; backup/encryption verification. No completion claimed for these areas.

Status counts: {"BLOCKED — EXTERNAL ACCESS REQUIRED":8,"IMPLEMENTED — TESTING REQUIRED":32,"BLOCKED — USER ASSISTANCE REQUIRED":27,"COMPLETE AND VERIFIED":14,"IN PROGRESS":5,"NOT STARTED":1}. Implemented status and technical verification are separate; implementation estimate is complete + implemented/testing required, not operational readiness.

- Checklist evidence commit 77c40b79e44df0488e4d6479246a6915a421960c: Vercel preview dpl_52BMZx3BZ5nv1r8A8idgE4Tiq2eH READY, target null (not production).

## Production migration preparation — December 4, 2026
- Read-only staging migration history inventory: 99 entries, 20 repository filename/alias matches, 79 unmatched. Inventory committed in d83fcdd5ff8fcf6a6d7fb27c17592b6cf4d1a612. Filename matches do not establish SQL equivalence; no raw staging migration payloads or employee data exported. Production baseline not inspected.
- Offline staging-only release packaging: scripts/prepare-release.mjs; explicit file allowlist, centralized public configuration, obsolete secure.html and legacy/test/source assets excluded, production target rejected. Initial CI exposed URL constructor shadowing and a separate hardcoded public key in bulk import HTTP headers; fixed in edcbddd6fc2a2be62a5f52c81d60822c5e1e29e3 and 748ef406d6deea645bf06dd645efc970ce45c68e. CI 47469799796 passed after both fixes: unit job 145515349870 recorded 95/95 tests, including three release preparation tests, and browser job 145515349636 passed original dashboard smoke. Generated release output is offline; currently deployed staging source has not switched to it.
- Nine additional rollback-only coverage eligibility assertions passed: rank, disabled account, approved leave and details, exact/over 18 continuous hours, certification gate and no persisted confirmed assignment. tests/staging-coverage-eligibility.sql, 835a0a8cf0636fb945293963258b2db0ac9e33cf. Cumulative distinct database assertions: 148. No concurrent approval or real signed-session acceptance claimed. Read-only catalog verified zero synthetic agencies remaining, zero tables without RLS, zero anonymous privileged functions, zero authenticated legacy transfer mutation grants.
- Production runbook: docs/production-migration-readiness.md (5130518d3c1d92f46e96806847ea2453a9307be1). No change to original 87 status counts: 14 technically verified, 32 implemented/testing required, 5 in progress, 27 user assistance, 8 external access, 1 not started. Production package approval, schema comparison, backup/restore rehearsal, Auth settings, signed JWT tests, remaining protected workflows and departmental sign-off remain blocking. No production inspection, writes, deployment or activation.

- Candidate-specific desktop/mobile browser smoke added to CI in 9e33a419af88119b6346c9571c2cdf17371120f0; run 47469932232 pending at initial check. Earlier staging deployment dpl_9M7KrYQxW68WgC2XWr4x8ox9WRxF READY for ee19c91f6f1522d1332494a81647e26292754329, target null. No production deployment.

## Database consolidation and remaining workflow evidence
- Captured live structural hashes (docs/staging-schema-fingerprint.json, 5170715be38722fe1f033c34f165a370beb53d9b; query sql/release_schema_fingerprint.sql, 80e6155d488299321fcfc7186f38b868ed377285). 65 ordinary tables, 4 sequences, 573 columns, 344 constraints, 115 indexes, 121 routines and 10 triggers; rerun matched the recorded hashes. No raw row data exported. This is a comparison baseline, not a restorable archive.
- Generic reference permission seed b17238815f1edd749a4dbfd9882490bd72ffde32: 15 permission keys, 67 role mappings, 8 role categories, exact-match/no-op and nonempty drift refusal. Live exact-match check rolled back; 3 scratch-table scenario tests passed (2ee813451baf3b3f85c045159b88cd3ef34abf40). No personnel assignments imported.
- Native private schema-only export script 1ca9754a4e7244f24bd4bb40b13e1ec25e97a9f4; guard tests in 5b1052b51ea4266dddf38e53fbecae4a1e43c1c3, CI 47470990557 passed unit and browser jobs. Native pg_dump capture and clean restore remain pending because the connector does not provide a direct authenticated PostgreSQL connection. No raw schema exported to public GitHub.
- Administrative lifecycle test suite 548c71a6c223e3cd169036328a10b2b83518148c: 15 rollback assertions passed, including two-admin review, protected admin target, cross-agency, duplicate and replay denial, audit and execution lock. No Auth Admin call or actual session revocation. 
- Five catalog assertions passed (fa160f04839a2a4641be547bbcb6f359b6a7b707): acknowledgment table direct access protection and uniqueness, legacy transfer lock, no anonymous privileged execution. No signing mutation or equipment persistence certified; same-person equipment approval and actual signing policy must be reconciled. Distinct database assertion/scenario total: 171 (148 + 3 seed scenarios + 15 admin + 5 catalog). Exact-match seed check also passed; no residual synthetic agencies.
- Previous packaged candidate mocked browser run 47469932232 succeeded. CI 47470990557 succeeded after adding schema-capture safeguards. Current staging code remains separate from production. Runbook docs/database-consolidation.md (91dc1b3e4d8b9f44e62651954267c3852a678976) records private export, rehearsal and additive migration sequence. No change to 87-item completion counts; 14 technically verified. No production inspection, modifications or activation.

## December 6 — independent workflow implementation and safeguards
- Staging-only private equipment tables and review candidate, policy receipt candidate: migration equipment_policy_private_candidates (0fdf81c2961cf7682db3f268237d4d0c19edf6d7); 21/21 rollback assertions passed (b4f230fc6811b984f54487f858b37b416ae02e4a). No public wrappers or anon/authenticated/service_role grants. Equipment submission signature and authorized routing/issuance still need approved policy and implementation; one assigned supervisor is tested, not all alternative supervisor routes. Same commander/maintenance reviewer pauses. Policy receipt tests bind assigned employee/version hash and explicit consent input, not actual approved consent text, signature validity or document bytes; signing remains disabled. 
- Coverage impacted rolling 336-hour windows and own time/coverage request tracking migration d7897f96dc6b22d3dd2fb1d566868e00189f44ad. Four calculation assertions passed b83a1ec08d239d26284b0a5b230475af362ef823; six personal tracker assertions passed cc2a5309dccbc6f12d76d3985e893fb0753fbbdf. Request display statuses updated ebc0a564, 87baf0e3. Existing coverage gate remains locked; simultaneous approvals and actual operational transfer remain unverified.
- Account preflight now rechecks both approving/requesting administrator authorizations: fb5739230bb1bfa5f2840328aa7d79a943ffb056. Expanded 17/17 lifecycle test suite 32e08fed94a0d1a4aa800eefdb001f1d3baaf5d1 adds two assertions; no account or session changed. Prior coverage eligibility, calculation boundaries, release security gates, leave workflow and role isolation suites rerun successfully. Distinct database/scenario assertions: 204 (171 + 21 + 4 + 6 + 2).
- Catalog 68/68 RLS tables, zero anonymous executable privileged functions, zero residual synthetic agencies, zero equipment rows, no direct equipment read grants for anon/authenticated/service_role. Security advisor: 44 authenticated definer WARN, one leaked-password WARN, 68 RLS-no-policy INFO. No full per-RPC or real Auth certification claimed.
- Updated live schema fingerprint 4f58e6f132ce05aee2f572939efad7d8e5c371f8 (68 tables, 4 sequences, 607 columns, 371 constraints, 121 indexes, 124 routines). Updated migration inventory 08b950a2a8dc5424c2a43806f75c76657ce66e32: 102 applied entries, 23 mapped, 79 unmatched. Native private schema export and isolated restore still pending; previous baseline superseded. No production changes.
- Original 87-item statuses unchanged: 14 technically verified; the partially implemented modules now have additional evidence, but remain incomplete. No full workflow certification inferred from private candidate tests.

## December 6 — independent continuation, issuance validation and authorization review
- Tested all 44 authenticated-callable public SECURITY DEFINER functions with simulated AAL1 claims and typed null arguments; all rejected with the exact authenticator verification required error. Suite tests/staging-all-privileged-aal1.sql (bf07351d0cafdad8bb070656cf8bdc06423fba28), rerun passed. This confirms the AAL1 guard, not real signed JWT/HTTP acceptance or all target-specific authorization. All 44 retain fixed search paths; no advisor warning dismissed.
- Private equipment issuance validator 9509b5c9240b988c9671a9b241e159e14ec7c6d3 and tests 8d122cf20ef9ff129d90a8b06f37614d046349c2: 14/14 assertions passed (approved processing state, invalid/unknown state, duplicate/unknown issuance, missing/zero/excess quantity). No issuance mutation or grant. Actual issuing authority and partial fulfillment procedures remain unresolved.
- Policy library excludes demonstration personnel identities from assigned-only visibility (9c78d12e11c53d951a1abaff6f2f66d5b67ab927); expanded resource suite 23/23 passed (bc9d98aa179da54450f4f2abb7c07659042d4b20), one new assertion. Actual policy files and signature consent/acceptance remain outstanding.
- Legacy staffing readiness endpoint previously returned agency-wide diagnostic counts to all active members; corrected to existing assigned-shift or department staffing scopes (d10661c4e16ab67a427015fc9dd4b721fb7579c1). Six rollback assertions passed (3aed9839c23f5d260e456be38fe8125564ed06a4), including officer empty view, assigned shift, non-patrol exclusion, command scope, cross-agency denial and lock flags. Existing planning, leave, equipment/policy and role isolation suites rerun successfully.
- Cumulative distinct database assertions/scenarios: 269 (204 + 44 + 14 + 1 + 6). Simulated SQL claims, private candidate validations and catalog checks are not operational acceptance. Catalog: 68/68 RLS tables, zero anonymous privileged functions, zero candidate function grants to anon/authenticated/service_role, zero residual synthetic agencies and equipment requests. Advisors remain 44 authenticated definer WARN, one leaked-password WARN, 68 RLS-no-policy INFO.
- Updated fingerprint e78eeb8decf36de6121726ff31d81e957ca3a845: 125 routines, 68 tables, 607 columns, 371 constraints, 121 indexes; updated migration inventory 622b6bd81cf4ca479cc819ef60753808f8099997: 105 recorded migrations, 26 mapped, 79 unmatched. Native export/restore pending. No production changes or operational activation. Original 87-item status counts unchanged (14 technically verified); no full equipment, policy, concurrency, notification, report or authentication certification inferred.

## December 6 — work-hour reporting completion and request-tracker regression
- Server-side work-hour report and warning acknowledgment require a 14-day America/Chicago midnight-to-midnight period (6fac242149d829b5bbd37a1f5f606536cb03a94e); revised role isolation fixture 0d2ace1a and future real signed-auth runner 540193f7 match calendar bounds. Existing 56-assertion role suite passed again. Native signed-auth runner not executed.
- 12/12 rollback assertions in tests/staging-work-hours-integration.sql (001511e83b46890bd686ac74f69f3ff4fe0b6872): all six work categories, approved partial absence reconciliation, overlapping patrol interval union, worked versus projected totals, own/assigned shift scope, external agency denial, DST windows, invalid reporting/acknowledgment periods, activation lock. Distinct cumulative database assertions/scenarios 281 (269+12); no fictional records persisted.
- Selected employee print isolation implemented 946df9c1 and wired 529e27df; print-only DOM clone excludes all unrelated dashboard content and interactive controls, includes six categories, totals, report dates, diagnostic label and generated timestamp, and cleans up immediately. Browser smoke 076b1739 verifies selected record isolation and missing-data print disable in desktop/mobile viewports; no physical printer or OS print dialog tested. Existing printable staffing/master reports unchanged.
- Request tracker fails closed on malformed responses instead of false empty state (93c0e3e1); initial CI failed because old mock omitted required response fields; corrected fixture and added invalid-response regression 6323116b. Actual renderer search/status filtering browser checks 2cfd3e586e9cabb814d82fd0cb9473d3c9edf928. Prior SQL scope and time/coverage status tests support this read-only integration; equipment still unavailable, so My Requests whole requirement remains incomplete.
- CI 47735565396 succeeded for 2cfd3e58: unit job 146354669026 recorded 102/102, zero failures; browser job 146354669343 passed print isolation, request filtering and dashboard locks on desktop/mobile for source and packaged candidate. Mocked browser tests do not establish real login or physical device acceptance.
- Schema fingerprint b71810f6 and migration inventory f07b974a updated: 106 applied migrations, 27 mapped, 79 unmatched. Catalog verified zero residual synthetic agencies, zero unprotected tables, zero anonymous privileged functions. Native export/restore remains pending. No production changes or activation.
- Five original work-hour requirements now technically verified within the stated scopes. Current counts: {"BLOCKED":35,"IMPLEMENTED":27,"COMPLETE AND VERIFIED":19,"IN PROGRESS":5,"NOT STARTED":1}. 19/87 technical verification (21.8%); operational certification remains 0/87. Implementation-or-verified count remains 46/87. Equipment authority/signature/issuance, policy file delivery/consent, legacy transfer policy, real Auth, official roster/rotation, native export/rehearsal and departmental approval remain unresolved. Other independently achievable work includes concurrency testing and per-RPC authorization review.

## December 7 — underdeveloped module reconciliation and deployment verification
- Coverage eligibility now shares reconciled work-hour source and checks recorded cross-agency work (32ecb11c1076d8abd623583252407c5baccc7e5f). Expanded coverage eligibility suite 13/13 (2ca3f20504fbb0f16e5936a7064da8df7b3ae613), including four new assertions. Exact 18 hours allowed, longer adjacent patrol/training/on-call work rejected, approved partial leave reconciled, inactive target agency rejected; finalization and operational coverage gates remain locked.
- On-call draft conflict correction (fd81f78c477eb472b1452f0c985890dc1fe88986); expanded planning suite 22/22 (b7b7a8cb56688c30375b644d02917007f5c77b5a), four new assertions for vacation, training, detail and cross-agency planned work. Existing duplicate date, overnight patrol and draft-rotation checks passed; live catalog confirms primary key (draft_id, work_date). One per draft date is verified; publication, operational activation, and wider detail conflict workflows remain incomplete.
- Notification explicit-result correction (b2eabfae5257c8ea7d8702f86e0190235ae2e5fd); 10/10 rollback checks (fb563b41c3bfc9434f08d79f0305abb1e89b6241) cover duplicate enqueue, null/stale result, retry state, replay, recorded success and audit. No external send or worker claim, no actual coverage notification workflow certification.
- Dashboard personal summary and cache invalidation (ec86e71a5df09dd60973969fb900c2a867b21286); three new UI regression tests (16c5eeadc4d574b0ec03f6a5cad78716a8c19a0e). Policy library malformed response now fails closed (3f70cfc51defcb31264ed62d2766ffd19311099a); no actual document delivery or signing. Equipment authority and signature acceptance unchanged. Retired six legacy shift/detail transfer mutation functions have no anon/authenticated/service_role execute grants (5cee120ec7e72cc7668ce79a8f6b0e347073be52); updated catalog suite (3e97a0829d9fccb7a3b3b25f4c0eab3fb80c3c68) confirms the lock, not a replacement approval workflow.
- December 7 independent recheck: coverage eligibility, planning, notification result and release security gate SQL suites all passed against Workforce Staging. No persistent synthetic agencies, zero ordinary workforce tables without RLS, zero anonymous executable privileged functions. Distinct cumulative assertion count remains 299 (281+4+4+10); reruns and expanded catalog check do not inflate totals. Schema fingerprint 97e1ab32 and inventory b7deef7a reflect 110 applied migrations, 31 mapped, 79 unmatched.
- GitHub CI 47736737539 completed successfully for b7deef7aafc918f8de5752a6fa65596ab594336e (unit job 146358416102, dashboard-browser job 146358416275); previous CI 47736511391 recorded 105/105 JS tests and successful desktop/mobile-sized source and packaged browser tests. Vercel independently queried deployment dpl_FstceiTstX3Y2JMmjx5obdPNGdvX, READY, Git source development/staffing-board, commit b7deef7aafc918f8de5752a6fa65596ab594336e, non-production target, URL https://nipd-workforce-staging-login-i1ke3n4x3-calebhenry11906-7402.vercel.app. READY is deployment metadata, not live employee acceptance.
- Two checklist items advanced within bounded technical scope: 18-hour restriction and one on-call assignment per draft date. Overtime category 9/9 technical, not operational. Current counts: {"BLOCKED — EXTERNAL ACCESS REQUIRED":8,"IMPLEMENTED — TESTING REQUIRED":25,"BLOCKED — USER ASSISTANCE REQUIRED":27,"COMPLETE AND VERIFIED":21,"IN PROGRESS":5,"NOT STARTED":1}. Total 21/87 (24.1%), 46/87 implemented or verified (52.9%), operational certification 0/87. Broader scheduling conflicts, activated on-call end-to-end recording, coverage notifications, security-detail transfer approval, policy acknowledgments, equipment and My Requests remain incomplete. Do not enable any operational workflow or modify production.

## December 11 — specifically requested Court Subpoenas addition (tracked separately)
- User authorized a new Court Subpoenas section: records clerk enters officer, case reference, court type (district or city) and appearance date/time; assigned officer electronically acknowledges receipt with server date/time; authorized personnel have department calendar; reminders as appearance approaches. No change to original 87-item denominator or 21 verified original requirements.
- Private staging candidate only: sql/court_subpoena_private_candidate.sql (ec588a788f52d0a7acbc0e8632d5304b1d925630); three RLS-protected tables, five private functions; all anon/authenticated/service_role grants revoked. Explicit proposed access designations; no real grants or case records. Owner-only rollback suite 16/16 passed (0dec83cd88d17a18ea1b3bb9dd7bc1559eb97946). No live signed JWT test or actual court service. Catalog confirms 0 records, 0 access grants, 0 receipts, 3 protected new tables and 0 callable candidate functions for the three roles. Proposed reminder lead times 7 days, 3 days, 24 hours and 2 hours (preview only; no worker or queued messages).
- Locked navigation and descriptive cards in index.html (7d5b6065c8e5ad2bec4c97a4786556fe4b112878); desktop/mobile test added (0967768ec150d2d42ee1c18b6ca77bb7ad69a88e). Interface is not a working entry or signing form. No claim of completed CI until observed. Fingerprint af9d84574ae692129ad5df880be4c6b3f1838978 reflects new schema; prior native export baseline superseded. Existing advisor warnings unchanged (44 authenticated definer, 1 leaked password; 71 RLS-no-policy INFO).
- Remaining: review applicable current court appearance/subpoena directives, certify case-reference classification and retention, designate records and calendar access, implement immutable change/cancellation history with fresh receipts for changed hearings, approved consent text and legal-service distinction, protect document delivery if approved, connect secure UI and reminder outbox, test rescheduling/cancellation/deduplication and actual authenticated delivery. No CAD/RMS/CJI integration. No real data, production change or operational activation.

- December 11 follow-up: integrated responsive Court Subpoenas tabs for My Subpoenas (receipt fields), Records Entry (officer, case, court, date/time and proposed PDF attachment), Department Court Calendar (columns, filter and print controls), and proposed reminders (26577d4d4e325eb4cbf9e903b979b60ba8b0ff24). No live records, fabricated counts, network requests, file upload or operational mutations in this interface; all entry, filter, signature and print controls disabled pending certification. Tab navigation enabled. Browser regression updated d130a33deb31c9fd10de73ee49a06060e3988cf5. Vercel independently returned READY for that non-production commit at https://nipd-workforce-staging-login-nect45g00-calebhenry11906-7402.vercel.app. CI 48727628956 pending at initial check; prior private foundation/navigation CI passed. Original 21/87 unchanged, no production change or activation.

## December 14, 2026 — independent court and workforce lifecycle development
- Court lifecycle migration bca5dae8483f1f9daaa881dab1cc4affc7c5bfe6: private change history and deduplicated reminder-intent tables. Reschedule creates a separate appearance and preserves original receipt; cancellation invalidates prior intents; no delivery worker or public RPC grants. Expanded court tests 32/32 passed (5753735182d2ae5b0dbb5ce4db0a3777b8104c32), 16 additional assertions beyond original 16. Two initial migration attempts rejected due to incorrect extraction of existing SQL function boundaries, verified rolled back; corrected migration succeeded. Existing unique occurrence constraint prevents rescheduling back to exactly a previously recorded date/time for the same case/officer/court; revision policy remains unresolved. Reminder cadence remains proposed and no real notifications sent.
- Private court filter and own 30-day dashboard summary, plus policy document byte integrity validator (3ad39c064c873f820516ecf5e170a41cb97c75c6); five new byte integrity checks passed (352c999a6551bea7a853a81416b54db7a375f291). Actual approved private storage retrieval, consent, signature acceptance and authenticated UI integration remain pending. Dashboard candidate not exposed or connected to real employee dashboard.
- Equipment private route and signed-submission receipt tables, submission candidate (525e6228e8b4387f62fcede788571c852531142f); expanded equipment/policy suite 27/27 passed (703753c3f30f3a5ccf42f688d54ff46aba65bb68), six new checks for explicit route, consent, exact snapshot digest, duplicate nonce rollback and disabled reviewer. No certified routes or real signatures; issuance authority, partial fulfillment, full request fields and approved consent remain unresolved.
- Read-only security detail pickup eligibility candidate (995dc2d91468dc5a58b7132527fba157171be12f); eight rollback assertions passed (2fb4f64919bb0cffa8af8ce242b078d06b8b370d), including no assignment mutation, cross-agency, approved training, overlapping work and exact/over 18-hour limit. Old automatic reassignment functions remain locked; two-supervisor approval writer and concurrency acceptance outstanding.
- Coverage finalization now revalidates current releasing supervisor and public decision takes the shared lock before parent/child locks (28d2ef5d811f7012de001d39247beaa748e61752). Five assertions passed (20939c3f1c8413d167433e9475eda79c165d8b2d). Initial side-effect assertion incorrectly assumed zero outbox rows despite fixture shift trigger; corrected to measure unchanged baseline and absence of coverage confirmation. No assignments or delivery committed. Actual concurrency tests and operational finalization remain blocked.
- Court calendar renderer supports daily/weekly/monthly Chicago calendar dates, court/officer/case filters and optional cancelled/rescheduled history when supplied authorized data; default remains null/locked. Changes & History controls added, disabled. Commits ff63d1e7b067e8e5f5b9e91ea0f2380d4792e71a, 863000f689af2e2b81e9b5740b682bb430298a24, b463d00728d80758d862125d21b95b1f68c69314, 55f82ac22d9d83c7090fe6152a775c2ee488327b. Initial browser smoke timed out finding case-number column; explicit header accessibility and diagnostic selector corrected. CI 49235765018 passed 105/105 unit tests (job 151470116059) and desktop/mobile source and packaged browser tests (job 151470115616), including fictional court rendering and lock. No real RPC connection, printing, upload, entry, electronic acknowledgment or reminder delivery activated.
- Live staging catalog 75/75 RLS tables, zero tables without RLS, zero anonymous privileged functions, zero exposed new private candidate functions, zero residual synthetic agencies, court records, reminders, changes, equipment routes and submission receipts. Advisors unchanged WARN: 44 authenticated definer and 1 leaked-password; 75 RLS-no-policy INFO. Fingerprint bd6d0f77f6c88c36cc112269075e783199548ee1 (652 columns, 405 constraints, 133 indexes, 137 routines, 79 relations including four sequences); inventory c91228aa6f6f11cd117141c6bf2708b30ecd6fca (116 migrations, 37 mapped, 79 unmatched). Distinct cumulative database assertions/scenarios 355 (315+16+5+6+8+5); no counting failed attempts or reruns. Vercel READY for c91228aa6f6f11cd117141c6bf2708b30ecd6fca non-production preview https://nipd-workforce-staging-login-f2w0yxq04-calebhenry11906-7402.vercel.app. Final documentation-only CI to be checked separately.
- Original checklist remains 21/87 technical (24.1%), 46/87 implemented or verified (52.9%), 0/87 formal operational signoff. No whole original requirement reclassified on the basis of private candidate or mocked browser tests. Court addition separately tracked. Remaining human-dependent blockers: current General Orders 124/125, authorized data classification/retention and document handling, electronic receipt wording and legal service distinction, Records/command access designations, equipment routes and issuing authority, real authentication/delivery, official roster/rotation, native export and isolated restoration, departmental release approval. No production changes or uncertified activation.
