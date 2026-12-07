# 01 - PingCastle findings: baseline vs seeded

Lab domain `hawkode.lab`, one DC (DC01, Windows Server 2025, hardened with the Microsoft Security Baseline in [hybrid-hardening-lab](https://github.com/Hawkode/hybrid-hardening-lab)). PingCastle Community Edition 4.1.2.0, `--healthcheck`, run on 07 Dec 2026.

- **Baseline:** DC01 as it was, before seeding.
- **Seeded:** after [`New-AdLabMisconfig.ps1`](../../lab/New-AdLabMisconfig.ps1) added the four misconfigurations.

## Scores

| Area | Baseline | Seeded | Change |
|---|---|---|---|
| **Global** | **55** | **55** | 0 |
| Stale Objects | 25 | 30 | +5 |
| Privileged Accounts | 30 | 45 | +15 |
| Trusts | 0 | 0 | 0 |
| Anomalies | 55 | 55 | 0 |

The global score is the worst of the four areas. Anomalies was already at 55, so a service account becoming Domain Admin didn't move the headline number. **Read the area scores, not just the global one.**

## Did PingCastle catch the seeded misconfigurations?

| Seeded misconfiguration | Caught? | How it shows |
|---|---|---|
| `jdoe` without Kerberos pre-authentication (AS-REP roastable) | Yes | New rule `S-NoPreAuth` (+5) |
| `SRV-APP01` with unconstrained delegation | Yes | New rule `P-UnconstrainedDelegation` (+5) |
| `svc-sql` in Domain Admins through `Helpdesk-T2` > `IT-Ops-Admins` | Yes, as a member | `svc-sql` listed in Admin Groups. Adds to `P-Delegated` (1 > 2 accounts, already at max points) and fires new rule `P-ProtectedUsers` (+10). The nesting chain itself isn't shown. |
| `svc-sql` has an SPN (Kerberoastable admin) | Partly | Marked as a service account in the Admin Groups table, and added to `S-AesNotEnabled` (1 > 2 accounts). No rule scores "admin account with an SPN" on its own. |

What PingCastle doesn't give: the path. It shows that `svc-sql` is effectively Domain Admin, not which groups make it so, and not who can reach it. That's the job of BloodHound in phase 2.

## Baseline findings (before seeding)

| Rule | Points | Finding | Lab decision |
|---|---|---|---|
| `A-BackupMetadata` | 15 | Last AD backup 15 days ago | Accept: lab, checkpoints cover it |
| `A-LAPS-Not-Installed` | 15 | No LAPS | Fix in phase 6: Windows LAPS |
| `A-AuditDC` | 10 | DC audit policy misses DPAPI activity (4692), Kerberos Service Ticket Operations (4769), Logoff (4634) | Fix before phase 5: 4769 is the Kerberoasting event |
| `A-MinPwdLen` | 10 | Default Domain Policy password length under 8 | Fix in phase 6 |
| `A-NotEnoughDC` | 5 | One DC | Accept: lab |
| `P-Delegated` | 20 | `Administrator` not marked "sensitive and cannot be delegated" | Fix in phase 6 |
| `P-SchemaAdmin` | 10 | Schema Admins not empty | Fix in phase 6 |
| `S-AesNotEnabled` | 10 | `Administrator` with no encryption types set | Fix in phase 6 |
| `S-ADRegistration` | 10 | Any user can join 10 computers (`ms-DS-MachineAccountQuota`) | Fix in phase 6 |
| `S-DC-SubnetMissing` | 5 | DC IPs not in an AD Sites subnet | Fix in phase 6 (quick) |

Plus 14 informational rules (0 points), including PowerShell audit, NetCease, anonymous rootDSE binding and Authenticated Users in Pre-Windows 2000 Compatible Access.

Not scored but worth knowing: the Entra Connect sync account (`MSOL_...`) has replication rights on the domain root, so it can read password hashes. That's expected while Entra Connect is installed, and it's removed with the Entra Connect clean-up.

## Lessons

- The global score hides privileged-account problems when another area is already worse.
- PingCastle catches all four misconfigurations as facts. It doesn't show attack paths.
- Point weights don't always match risk. A Kerberoastable Domain Admin adds no points on its own here.
- A hardened DC still scores 55. The Microsoft Security Baseline covers DC settings, not AD hygiene (LAPS, machine account quota, Protected Users, audit coverage).
