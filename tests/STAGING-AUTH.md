# Staging real authentication tests

Never use production or real personnel accounts. Create two isolated fictional agencies in Workforce Staging and eight dedicated Auth users with confirmed nipd-test-...@example.invalid addresses, passwords and verified TOTP factors. Assign Officer, Corporal, Sergeant, Lieutenant, Captain, Chief, a Civilian or Officer with a technical System Admin appointment, and an external agency Officer. The Sergeant must be the Officer's direct supervisor. No other agency memberships or operational assignments are permitted.

Configure environment workforce-staging-auth-tests in GitHub Settings > Environments, restrict deployment branches to development/staffing-board, and use required reviewers if supported. Store NIPD_STAGING_PUBLISHABLE_KEY and NIPD_AUTH_FIXTURES as environment secrets. Never paste credentials into chat, source code or logs.

Fixture JSON shape (placeholders only):
```json
{"agency":"<fictional agency UUID>","externalAgency":"<second fictional agency UUID>","accounts":[{"role":"Officer","id":"<auth user UUID>","email":"nipd-test-officer@example.invalid","password":"<unique password>","factorId":"<verified TOTP factor UUID>","totp":"<base32 secret>"}]}
```
Repeat the account object for all eight roles, using labels exactly as in the runner. Confirm all identities and memberships before running. The runner creates and approves one fictional historical time entry per successful run and retains its audit history; run only in isolated agencies. No coverage activation or operational publication is performed.

Run offline: node --test tests/staging-real-auth.test.mjs
Run live from a trusted terminal with the two secrets supplied via environment and NIPD_STAGING_CONFIRM=fictional-only: node tests/staging-real-auth.mjs

The manual GitHub workflow may not appear until its definition exists on the default branch; do not merge into production merely to enable it. The offline tests run on development branch pushes. A failed live test is not a security certification; review the exact failed assertion without printing tokens. Suspension via a real administrator workflow and MFA enrollment itself are separate tests not included here.
