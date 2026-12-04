# 01 - PingCastle: AD health check

PingCastle reads Active Directory over LDAP and scores its risk. It changes nothing. Use it first: it gives a single score to track and a list of the worst problems.

## What you get

- A risk score from 0 to 100 for each of four areas: Stale Objects, Privileged Accounts, Trusts, Anomalies. Lower is better.
- The global score is the worst of the four, so one bad area drags the whole result.
- An HTML report for people and an XML report for comparing runs.

## Prerequisites

| Item | Detail |
|---|---|
| Machine | Windows x64. In production, an admin workstation, not a DC. |
| Account | A normal domain user covers most checks. An admin account gives more complete results for some of them. |
| Network | LDAP (389) and the usual domain ports to a DC |
| Licence | Community Edition is free for an organisation auditing its own AD. Auditing other organisations needs a paid licence. |
| Approval | Production: a change or approval record, even though it only reads |

## Get it

- `netwrix.com > PingCastle > Community Edition > download` - extract to `C:\Tools\PingCastle`
- `File Explorer > PingCastle.exe > Properties > Digital Signatures` - check it's signed by the vendor

## Run

- `Admin workstation > PowerShell > run` - Windows PowerShell 5.1 or 7

```powershell
cd C:\Tools\PingCastle
.\PingCastle.exe --healthcheck --server contoso.com
```

- Output: `ad_hc_contoso.com.html` and `ad_hc_contoso.com.xml` in the same folder.
- ⚠ Each run overwrites the last one. Rename the files straight away:

```powershell
$tag = 'baseline'   # baseline, seeded, hardened, or a date
Rename-Item .\ad_hc_contoso.com.html "ad_hc_contoso.com_$tag.html"
Rename-Item .\ad_hc_contoso.com.xml  "ad_hc_contoso.com_$tag.xml"
```

- Move both files to a restricted location. In this repo that's `reports/raw/`, which git ignores.

## Read the report

- Start with the global score, then the area with the highest score.
- For each rule that fires: what it found, the points it costs, the affected objects.
- Sort findings into: fix now (privileged accounts, delegation), plan (stale objects), accept with a reason.
- Check the Privileged Accounts section against what you expect. Anything nested into Domain Admins that you didn't know about is the first fix.

## Verify

- The report header shows the right domain and today's date.
- The rerun after fixes shows a lower score, and the fixed rules no longer fire.

## Gotchas

- The report lists real account names, hostnames and the domain SID. Treat it as sensitive.
- Some AV products flag security tools. Get the binary from the vendor site only and check the signature.
- Entra Connect's sync account has replication rights. PingCastle reports it. That's expected in a hybrid domain, but check it's the only account with those rights.

## Production notes

- Read-only, but still log it: date, account used, where the report is stored.
- Results stay on internal systems. Never commit a production report to this repo, sanitised or not.
- Run it again after each fix batch and keep the XML files to show the trend.
