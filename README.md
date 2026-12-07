# identity-assessment

A repeatable method for assessing Active Directory and Entra ID security with four free tools: PingCastle, BloodHound CE, Maester and ScubaGear. Each tool runs against a test domain seeded with known misconfigurations, so every finding can be checked against what was planted. Then the misconfigurations are fixed and everything is scanned again.

> All findings in this repo come from an isolated test domain (`hawkode.lab`) and an empty lab tenant. No real environment data.

## Scope

| Area | Tool | Reads |
|---|---|---|
| AD risk score | PingCastle | On-prem AD over LDAP |
| AD attack paths | BloodHound CE + SharpHound | On-prem AD |
| Entra ID configuration | Maester | Microsoft Graph |
| Entra ID configuration against CISA baselines | ScubaGear | Microsoft Graph |

Method: Build > Attack > Detect > Investigate > Harden.

## Repo layout

| Folder | What's in it | Safe in production |
|---|---|---|
| [`runbook/`](runbook/) | How to run each tool: prerequisites, permissions, commands, how to read the results | Yes. All four tools only read. |
| [`lab/`](lab/) | Scripts that seed and remove the misconfigurations | ⚠ No. Lab only. |
| [`docs/findings/`](docs/findings/) | Sanitised lab results, before and after | - |
| [`tests/`](tests/) | Pester tests for the scripts, AD mocked | - |

## Status

| Phase | Work | Status | Tested in |
|---|---|---|---|
| 1 | Seed script (`New-AdLabMisconfig.ps1`) | Done | Lab |
| 1 | Remove script (`Remove-AdLabMisconfig.ps1`) | Done | Offline (lint, stubbed dry run) |
| 1 | Pester tests and CI (Windows PowerShell 5.1 and 7) | Done | CI |
| 1 | PingCastle runbook | Done | - |
| 1 | PingCastle baseline scan (DC01 before seeding) | Done | Lab |
| 1 | Seed DC01 | Done | Lab |
| 1 | PingCastle scan of the seeded domain | Done | Lab |
| 1 | PingCastle findings write-up | Done | Lab |
| 2 | BloodHound CE: collect, attack paths | Done | Lab |
| 2 | BloodHound findings write-up | Done | Lab |
| 3 | Maester against the lab tenant | Planned | Lab |
| 4 | ScubaGear against the lab tenant (Entra only) | Planned | Lab |
| 5 | Detect: Kerberoasting and AS-REP roasting | Planned | Lab |
| 6 | Harden, rescan, before/after write-up | Planned | Lab |

## Lab layout

| Machine | Role | Notes |
|---|---|---|
| DC01 | Domain controller for `hawkode.lab`, Windows Server 2025 | Built and hardened in [hybrid-hardening-lab](https://github.com/Hawkode/hybrid-hardening-lab). Checkpoint `pre-assessment-lab` before seeding. |
| KALI01 | BloodHound CE (phase 2) | Same Hyper-V host |
| Lab tenant | Maester and ScubaGear target | Emptied, Entra ID Free, three accounts left |

- The host has 16 GB of RAM. Collect with SharpHound first, then shut DC01 down before starting BloodHound CE.
- IPs in these docs use the `192.0.2.0/24` documentation range.

## Runbooks

1. [PingCastle: AD health check](runbook/01-pingcastle.md)
2. [BloodHound CE: AD attack paths](runbook/02-bloodhound.md)

## Findings

1. [PingCastle: baseline vs seeded](docs/findings/01-pingcastle.md)
2. [BloodHound: attack paths](docs/findings/02-bloodhound.md)

## Running the tests

- `Any machine > PowerShell 7 > run` - no domain needed, AD cmdlets are mocked

```powershell
Import-Module Pester -RequiredVersion 5.7.1
Invoke-Pester ./tests -Output Detailed
Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
```

## Lab vs production

- The `lab/` scripts never run in production.
- All four tools only read, but Defender and most EDR products flag SharpHound as a hack tool. Get written approval before running it at work.
- Production results stay on internal systems. They never go into this repo, sanitised or not.
- Reverting a DC checkpoint is safe here because there is one DC. In a multi-DC domain it causes USN rollback.

## Licence

[MIT](LICENSE)
