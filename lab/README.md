# lab/

⚠ **Lab only.** These scripts weaken Active Directory on purpose. Never run them in a production domain.

They seed known misconfigurations into the test domain, so each tool's findings can be checked against what was planted.

## Scripts

| Script | Runs on | What it does |
|---|---|---|
| [`New-AdLabMisconfig.ps1`](New-AdLabMisconfig.ps1) | DC01 or admin workstation with RSAT, Domain Admin, Windows PowerShell 5.1 or 7 | Creates the `LabSeed` OU with the misconfigurations below. Idempotent: a second run creates no duplicates. Supports `-WhatIf`. |
| [`Remove-AdLabMisconfig.ps1`](Remove-AdLabMisconfig.ps1) | Same | Exports the seeded objects to CSV, takes `IT-Ops-Admins` out of Domain Admins, deletes the `LabSeed` OU. Asks for confirmation. Supports `-WhatIf`. |

## Seeded misconfigurations

| Misconfiguration | Object | Why it's bad |
|---|---|---|
| Nested admin group chain | `Helpdesk-T2` > `IT-Ops-Admins` > Domain Admins | Anyone added to a "helpdesk" group becomes Domain Admin without it showing in the Domain Admins member list |
| Privileged service account with an SPN | `svc-sql` | Any domain user can request its Kerberos ticket and crack the password offline (Kerberoasting). Password never expires. |
| No Kerberos pre-authentication | `jdoe` | Anyone can request an encrypted reply for this user and crack it offline (AS-REP roasting) |
| Unconstrained delegation | `SRV-APP01` | Whoever controls this computer can capture Kerberos tickets of users who connect to it, including admins |

## Usage

- `Hyper-V host > PowerShell (admin) > run` - checkpoint first

```powershell
Checkpoint-VM -Name DC01 -SnapshotName 'pre-assessment-lab'
```

- `DC01 > PowerShell (admin) > run`

```powershell
.\New-AdLabMisconfig.ps1 -WhatIf
.\New-AdLabMisconfig.ps1
```

## Verify

```powershell
Get-ADGroupMember 'Domain Admins' -Recursive | Select-Object SamAccountName
Get-ADUser -Filter 'ServicePrincipalName -like "*"' -Properties ServicePrincipalName | Select-Object SamAccountName, ServicePrincipalName
Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true' | Select-Object SamAccountName
Get-ADComputer -Filter 'TrustedForDelegation -eq $true' | Select-Object Name   # DCs show too
```

## Rollback

- Restore the checkpoint: `Restore-VMCheckpoint -VMName DC01 -Name 'pre-assessment-lab'`
- Or run `.\Remove-AdLabMisconfig.ps1`

Events the seed leaves on the DC: 4720 user created, 4741 computer created, 4728 member added to a global security group, 4738 user changed.
