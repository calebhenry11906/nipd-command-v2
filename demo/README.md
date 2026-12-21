# NIPD Command v2 — Presentation Sandbox
This standalone browser-only demo intentionally has no production or staging connection. All identities, rosters, records, approvals, time values, policies, notifications and court data are fictional. It is public by design; no credentials, sensitive records or real operational data may be included. Persona switching is a presentation feature, not authentication, authorization or operational certification. Actions update in-memory fixtures and are discarded on reload or reset. No email, network API or actual database write occurs. The fixture calculations and approval scenarios illustrate the workflows; they are not an operational implementation or proof of production behavior. 
Run locally: `python -m http.server 8765 --directory demo` from repository root. 
`node demo/test-model.cjs` runs the fictional workflow model in a VM.
`node demo/test-demo.cjs` runs the interactive browser workflow against the local server when Playwright and Chromium are available.
The presentation is isolated from the existing app; do not merge it into a production release or enable uncertified real workflows.

## Verification (December 21, 2026)
- Public demo: https://nipd-command-demo.vercel.app/ (separate Vercel project, deployment dpl_6C2bH9JTmYHCdbc8nm65sn67UmgA, READY).
- Local VM model passed all 17 renderers and linked simulated workflows. Live Chrome opened every module, approved a coverage request twice (Alpha Jan 4 moved from 4/5 to 5/5), submitted and approved a vacation request twice, then verified the request tracker and in-app notifications. Reload restored fixture state. Desktop layout visually checked.
- Local Playwright could not launch because the Chromium executable was missing; mobile browser test remains unexecuted. No live authentication, email delivery, actual data mutation or production acceptance claimed.
