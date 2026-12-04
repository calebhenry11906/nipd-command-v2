# Original department-wide launch checklist — conservative certification baseline

December 4, 2026. Feature freeze. Staging only. No item is marked COMPLETE AND VERIFIED solely on simulated tests, code changes, or prior unverified statements. This is a conservative baseline, not a claim of no implementation progress. Operational and real-auth evidence is still required. Denominator: 87. Verified operational completions recorded: 0.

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
- IMPLEMENTED — TESTING REQUIRED — Verify employee contact information access restrictions.

## 3. Permissions and Authorization

- BLOCKED — EXTERNAL ACCESS REQUIRED — Complete the eight fictional authentication test accounts.
- IMPLEMENTED — TESTING REQUIRED — Test Officer, Corporal, Sergeant, Lieutenant, Captain and Chief permissions.
- IMPLEMENTED — TESTING REQUIRED — Test System Administrator permissions separately from rank.
- IMPLEMENTED — TESTING REQUIRED — Verify unauthorized approval attempts are rejected.
- IMPLEMENTED — TESTING REQUIRED — Verify employees cannot approve their own requests.
- IMPLEMENTED — TESTING REQUIRED — Verify cross-agency access is denied.
- IMPLEMENTED — TESTING REQUIRED — Verify restricted personnel information remains protected.

## 4. Patrol Scheduling and Staffing

- BLOCKED — USER ASSISTANCE REQUIRED — Confirm Alpha, Bravo, Charlie and Delta rosters.
- BLOCKED — USER ASSISTANCE REQUIRED — Certify the official two-week patrol rotation.
- BLOCKED — USER ASSISTANCE REQUIRED — Confirm eight-week rotation dates and day/night changes.
- IMPLEMENTED — TESTING REQUIRED — Verify automatic schedule generation.
- BLOCKED — USER ASSISTANCE REQUIRED — Establish acting supervisor assignments.
- IMPLEMENTED — TESTING REQUIRED — Verify minimum staffing of five qualified personnel.
- IMPLEMENTED — TESTING REQUIRED — Verify manpower and supervisory shortage calculations.
- IMPLEMENTED — TESTING REQUIRED — Test daily, weekly and monthly calendars.
- BLOCKED — USER ASSISTANCE REQUIRED — Approve and publish the initial master schedule.

## 5. Vacation and Training

- BLOCKED — USER ASSISTANCE REQUIRED — Enter existing approved vacation and training dates.
- IMPLEMENTED — TESTING REQUIRED — Verify employee leave submission.
- IMPLEMENTED — TESTING REQUIRED — Verify Sergeant first-level approval.
- IMPLEMENTED — TESTING REQUIRED — Verify Lieutenant final approval.
- IMPLEMENTED — TESTING REQUIRED — Verify denial and cancellation workflows.
- IMPLEMENTED — TESTING REQUIRED — Verify approved absences automatically affect staffing.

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
- IMPLEMENTED — TESTING REQUIRED — Verify one on-call assignment per day.
- IMPLEMENTED — TESTING REQUIRED — Verify activated on-call hours are recorded.
- IMPLEMENTED — TESTING REQUIRED — Verify conflicts with patrol schedules, vacation and training.

## 8. Overtime and Time Management

- IMPLEMENTED — TESTING REQUIRED — Verify regular patrol hours.
- IMPLEMENTED — TESTING REQUIRED — Verify overtime and security detail hours.
- IMPLEMENTED — TESTING REQUIRED — Verify hours worked for other divisions.
- IMPLEMENTED — TESTING REQUIRED — Verify training and activated on-call hours.
- IMPLEMENTED — TESTING REQUIRED — Test employee time submissions and supervisory approvals.
- IMPLEMENTED — TESTING REQUIRED — Test historical time corrections.
- IMPLEMENTED — TESTING REQUIRED — Verify 120-hour warnings within a two-week period.
- IMPLEMENTED — TESTING REQUIRED — Verify the 18-hour continuous-work restriction.
- IMPLEMENTED — TESTING REQUIRED — Verify printable employee work-hour reports.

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
- IN PROGRESS — Prepare employee login instructions.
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
