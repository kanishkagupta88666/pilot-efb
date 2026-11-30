# Security

How Pilot EFB protects data in this prototype, and where its limits are. Access rules are detailed in [ACCESS_CONTROL.md](ACCESS_CONTROL.md).

## Authentication

- `POST /api/auth/login/` checks a password against the prototype accounts file (`EFB_ACCOUNTS_FILE`), which stores Django password hashes and is ignored by Git.
- The response is a token signed with Django's signing framework (salted, with the account ID), valid for `EFB_SESSION_DAYS`.
- Every other endpoint, except `/api/health/`, needs `Authorization: Token <token>`. Django REST Framework tokens issued with `manage.py drf_create_token` are also accepted, for scripts.
- Only that header counts. Session cookies, `X-EFB-*` headers and names in request bodies are never treated as identity, so a page on the same origin cannot act for a user, and CSRF does not apply.

## Authorization

- **Reading** always needs sign-in in a normal installation; there is no environment variable to turn that off. Only the browser-test settings open reading.
- Every read checks fleet, role and revision access in `backend/documents/access.py`. A document or revision the account may not read answers as not found.
- **Writing** is off unless enabled, and then needs the right account:

| Endpoint | Enabled by | Who may use it |
|---|---|---|
| `POST /api/annotations/sync/` | `EFB_ANNOTATION_SYNC_ENABLED` | Any signed-in account; owner is the token's account; only manuals it may read |
| `POST /api/audit/events/` | `EFB_DEVICE_AUDIT_ENABLED` | Any signed-in account; actor is the token's account |
| `GET /api/audit/events/`, `GET /api/audit/verify/` | Always on | Administrators |
| `/api/documents/{docId}/draft/...` | `EFB_AUTHORING_ENABLED` | Administrators |
| `/api/integration/...` | `UDL_INTEGRATION_ENABLED` | Signed-in accounts, filtered by fleet |

With a feature off, its endpoints answer `403 FEATURE_DISABLED`. Without a valid token: `401 AUTHENTICATION_REQUIRED`. Without permission: `403 FORBIDDEN`.

## Secrets

- The Team A consumer token (`UDL_EFB_TOKEN`) lives only in the server's environment. It is sent only server to server, is never returned by an endpoint or sent to the browser, and is not logged.
- `backend/.env`, other `.env` variants, databases, the accounts file and installed packages are ignored by Git. `backend/.env.example` holds placeholders only.

## Data handling

- **XML** is parsed with external entities, DTDs and network access disabled.
- **Release packages** are size-limited and checked entry by entry (no paths, links, encrypted or duplicate entries) before any file is used; every file must match its SHA-256 checksum.
- **Audit events** are hash-chained, and `GET /api/audit/verify/` detects tampering.
- **Unexpected errors** return a fixed message; details are logged on the server only.

## On the device

- A different account signing in removes the previous account's saved manuals before the session starts.
- Annotations are stored per account, and the last account's are hidden after sign-out.
- Saved manuals stay readable after the session expires (emergency reading) until another account signs in.

## Limits of the prototype

- Accounts are local and static; there is no enterprise identity provider.
- Tokens cannot be revoked before they expire. Sign-out discards the token on the device only.
- SSI topics are marked, not restricted, and saved manuals are not encrypted on the device beyond the browser's own storage protection.
- The development server is not a production deployment; HTTPS and a web server are needed for real use.

## Tests

`backend/documents/test_security.py` and `test_access.py` cover refusals without a token, with spoofed identity, without permission and across fleets. `frontend/e2e-auth/` repeats the main checks against a running server.
