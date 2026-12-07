# 02 - BloodHound findings: attack paths in the seeded domain

Same lab domain `hawkode.lab`, same seeded misconfigurations as [01-pingcastle](01-pingcastle.md). SharpHound 2.18.0 collected `All` methods on 07 Dec 2026 (351 objects: 20 users, 2 computers, 90 groups). BloodHound CE 9.10.1 read the data.

Where PingCastle says *what* is wrong, BloodHound shows *the path*: how a low-privilege foothold reaches Domain Admin.

## Finding 1: a "helpdesk" service account is Domain Admin

`svc-sql` is three group hops from Domain Admins, through a chain no one would spot in the Domain Admins member list.

![svc-sql path to Domain Admins](img/bh-path-svc-sql-to-da.png)

`svc-sql` > `Helpdesk-T2` > `IT-Ops-Admins` > `Domain Admins`, every edge a `MemberOf`.

Why it matters: the Domain Admins membership shows only `IT-Ops-Admins` and `Administrator`. `svc-sql` never appears there. PingCastle listed `svc-sql` as an admin but not the chain that makes it one. BloodHound draws the chain, so you see that adding someone to a group called "Helpdesk-T2" hands them Domain Admin.

## Finding 2: that Domain Admin is Kerberoastable

![Kerberoastable Tier Zero accounts](img/bh-kerberoastable-svc-sql.png)

`svc-sql` has an SPN, so any domain user can request its service ticket and crack the password offline. Combined with finding 1, that is the whole attack: Kerberoast `svc-sql`, crack it, and you are Domain Admin. No admin rights needed to start.

## Finding 3: an AS-REP roastable user

![AS-REP roastable users](img/bh-asrep-jdoe.png)

`jdoe` does not require Kerberos pre-authentication, so an attacker can request an encrypted blob for the account and crack it offline, without even one valid credential. A weaker foothold than Kerberoasting, because it needs no account at all.

## Finding 4: unconstrained delegation

![Computers with unconstrained delegation](img/bh-unconstrained-delegation.png)

Two results: `SRV-APP01` (seeded) and `DC01` (expected: every domain controller has unconstrained delegation). The point of this finding is reading it correctly. The tool flags both; you have to know `DC01` is normal and `SRV-APP01` is not. Whoever controls `SRV-APP01` can capture the Kerberos tickets of any user who connects to it, admins included.

## PingCastle vs BloodHound

| | PingCastle | BloodHound |
|---|---|---|
| Question | How healthy is the domain? | How do I get from A to Domain Admin? |
| Output | A score and a list of findings | A graph of attack paths |
| svc-sql in Domain Admins | Listed as an admin | Shows the three-hop group chain |
| Best for | Tracking risk over time, management reporting | Planning (attacker) or closing (defender) a specific path |

They answer different questions. PingCastle is the regular health check; BloodHound is the path analysis. Run both.

## Lessons

- Nested groups hide privilege. A member list two levels up tells you nothing. BloodHound resolves it; a human reading group memberships will not.
- One account can chain two problems. `svc-sql` is Kerberoastable **and** Domain Admin, so a single crack is full compromise.
- The tool flags the expected alongside the real. Unconstrained delegation on a DC is normal; on a member server it is a finding. You need to know the difference.
- Defender blocked the on-disk SharpHound collector by default. The collection only ran after real-time protection was turned off in the lab. On a managed endpoint, that default block is a control working.
