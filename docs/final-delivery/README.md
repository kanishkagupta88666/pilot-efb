# Final delivery documentation

Final documentation for the Pilot EFB prototype, prepared after the feature freeze on 30 November 2026 for the 2 December 2026 client demonstration and the technical handover.

| Document | Audience | What it covers |
|---|---|---|
| [Demonstration guide](DEMONSTRATION_GUIDE.md) | Presenters and project managers | Demonstration objective, feature priorities (P0–P2), the integrated Team A → Team B sequence, the four annotation scenarios, account scenarios, 15–20, 10 and 5 minute scripts, effective-date effects on 2 December, preparation checklists, limitations, fallbacks and what not to demonstrate |
| [Technical handover and access guide](TECHNICAL_HANDOVER_AND_ACCESS_GUIDE.md) | Engineers taking over the prototype | Architecture (Mermaid diagrams), technology stack, repository access, services and ports, accounts and how to obtain credentials, operation, back-end and front-end structure, API reference, the `udl-release/1` package format, offline design, testing, CI, security, troubleshooting and a handover checklist |
| [Development change log, 29–30 November](DEVELOPMENT_CHANGELOG_NOV29_NOV30.md) | Managers and consultants | Plain-language record of the final integration: timeline, problems and fixes, pull requests #20–#25, UI improvements, testing progression, before and after, what remains, and an executive summary |

## Baseline

- **Pilot EFB:** `main` at `7842413`.
- **Team A:** validated on `add/fixes` at `23e6090`.
- **Live acceptance:** 14 of 14 formal acceptance tests passed against Team A's application.
- **Automated tests:** 644 distinct test cases and 1,069 executions, counted across the reported validation runs. They are not a single run against the final commit.

## Not included

These public versions leave out credentials and where they are stored, machine-specific paths, private-repository details, internal decision records, individual contribution assessments and internal screenshots. Those are kept in the team's internal records.

This is a prototype built with synthetic data. It is not production-ready, and it has not completed acceptance on a physical iPad.
