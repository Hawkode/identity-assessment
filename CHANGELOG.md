# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- Lab scripts failed in Windows PowerShell 5.1: `Stop-Transcript` there has no `-WhatIf`, so a `-WhatIf` run errored and left the transcript open, which then blocked the next run. The transcript now closes in both 5.1 and 7.

### Changed
- CI also runs the Pester tests in Windows PowerShell 5.1, the version the lab scripts run in on a DC

### Added
- `runbook/02-bloodhound.md`: SharpHound collection (incl. the Defender AMSI runtime block and the lab workaround), BloodHound CE install and ingest on Kali, the four attack-path queries with Cypher
- `docs/findings/02-bloodhound.md`: four attack-path findings with screenshots (svc-sql to Domain Admins, Kerberoastable, AS-REP roastable, unconstrained delegation), PingCastle vs BloodHound, lessons
- `docs/findings/01-pingcastle.md`: PingCastle baseline vs seeded scores, which seeded misconfigurations were caught and how, baseline findings with lab decisions, lessons
- README with scope, repo layout, phase status, lab layout and lab vs production notes
- `lab/New-AdLabMisconfig.ps1`: seeds a nested admin chain into Domain Admins, a Kerberoastable privileged service account, an AS-REP roastable user and a computer with unconstrained delegation. Idempotent, `-WhatIf`, transcript.
- `lab/Remove-AdLabMisconfig.ps1`: exports the seeded objects to CSV, removes the chain from Domain Admins, deletes the seed OU
- `lab/README.md`: what each misconfiguration is and why it's bad, usage, verify, rollback
- `runbook/01-pingcastle.md`: prerequisites, run, read the report, gotchas, production notes
- `docs/findings/README.md`: sanitise rules for published results
- `tests/LabScripts.Tests.ps1`: Pester tests for both lab scripts with AD mocked
- CI: PSScriptAnalyzer and Pester on every push and pull request
- MIT licence
- Dependabot: monthly version updates for the GitHub Actions used in CI
