# 02 - BloodHound CE: AD attack paths

PingCastle scores a domain. BloodHound answers a different question: starting from a compromised account, what is the path to Domain Admin? It reads the same AD data over LDAP, but maps it as a graph of who can reach what.

Two parts, and the split matters:
- **SharpHound** collects the data. It runs inside the network, as any domain user, and is noisy (the detection target in phase 5).
- **BloodHound** reads the data. It runs offline on the analyst's (or attacker's) own machine. The target network never sees it.

## Prerequisites

| Item | Detail |
|---|---|
| Collector | SharpHound, from the SpecterOps GitHub releases. Any domain user can run it; no admin needed. |
| Reader | BloodHound CE. In this lab it runs on KALI01 (`apt install bloodhound`, started with `bloodhound-setup` then `bloodhound-start`). |
| Account | A standard domain user is enough to collect almost everything. |
| Approval | Production: written approval first. Defender and most EDR flag SharpHound as a hack tool. |

## Collect with SharpHound

Lab note: collection was run on DC01 because it was the convenient box. In a real assessment you run it from any domain-joined host, as a normal user.

- `Host > PowerShell > download the SharpHound zip and its .sha256 from the SpecterOps releases page`
- Verify the hash before use:

```powershell
$expected = (Get-Content .\SharpHound_<ver>_windows_x86.zip.sha256 -Raw).Split(' ')[0].Trim()
(Get-FileHash .\SharpHound_<ver>_windows_x86.zip -Algorithm SHA256).Hash -eq $expected
```

- `Collector host > PowerShell > run`

```powershell
.\SharpHound.exe -c All --domain contoso.com --outputdirectory .\out
```

- Output: a timestamped `*_BloodHound.zip` (plus a `.bin` cache you can ignore).

### ⚠ Defender blocks SharpHound at runtime

A folder exclusion is not enough. Defender's AMSI engine scans the executable in memory when it launches and kills it, even from an excluded folder. In the lab, to get the collection, real-time protection was turned off for the run:

```powershell
Set-MpPreference -DisableRealtimeMonitoring $true    # LAB ONLY
.\SharpHound.exe -c All --domain contoso.com --outputdirectory .\out
Set-MpPreference -DisableRealtimeMonitoring $false   # turn it straight back on
```

That block is itself a result: on a managed endpoint, Defender stops the on-disk collector by default. This is the endpoint half of the Detect phase. Attackers get around it by running the `.ps1` in memory, or executing the assembly from a C2 framework without touching disk. See phase 5 for detecting the collection by its behaviour, not its file.

## Read in BloodHound CE

- `KALI01 > bloodhound-setup` (first run), then `bloodhound-start`. Note the one-time admin password it prints.
- `Firefox > http://localhost:8080` > sign in as `admin` > set a new password.
- Move the zip to KALI01 (lab method: a short-lived `python -m http.server` on the collector host, download in Kali's browser, then stop the server).
- `Administration > File Ingest > Upload File(s) > the zip`. Wait for status `Complete`. Ingest also runs an analysis pass.

## The four queries

### 1. Shortest path: svc-sql to Domain Admins
- `Explore > Pathfinding`
- Start node: `svc-sql`. Destination node: `Domain Admins`. (Use the swap arrows if they end up reversed.)
- Result: `svc-sql` > `MemberOf` > `Helpdesk-T2` > `MemberOf` > `IT-Ops-Admins` > `MemberOf` > `Domain Admins`.

### 2. Kerberoastable privileged accounts
- `Explore > Cypher > saved queries (folder icon) > search "kerberoast"`
- Run **Kerberoastable members of Tier Zero / High Value groups**. Result: `svc-sql`.
- All Kerberoastable accounts, if you want the wider list, paste:

```cypher
MATCH (u:User) WHERE u.hasspn = true AND u.enabled = true AND NOT u.objectid ENDS WITH '-502' RETURN u
```

### 3. AS-REP roastable users
No saved query ships for this. In the Cypher box:

```cypher
MATCH (u:User) WHERE u.dontreqpreauth = true RETURN u
```

Result: `jdoe`.

### 4. Computers with unconstrained delegation

```cypher
MATCH (c:Computer) WHERE c.unconstraineddelegation = true RETURN c
```

Result: `SRV-APP01` (seeded) and the DC (`DC01`, expected: every DC has unconstrained delegation). Knowing which is normal is the point.

## Production notes

- SharpHound is read-only, but still gets approval and a change record, because EDR will alarm on it.
- Collect from a standard workstation and account, to mirror a real attacker's starting point.
- Keep the zip and any screenshots on internal systems. They map every privileged path in the domain.
- Re-collect after hardening to confirm the paths are gone (phase 6).
