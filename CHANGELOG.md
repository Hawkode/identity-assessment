# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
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
