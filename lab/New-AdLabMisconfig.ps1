<#
.SYNOPSIS
    Seeds deliberate AD misconfigurations for the assessment lab. LAB ONLY.
.DESCRIPTION
    Creates an isolated OU and, inside it:
    - Helpdesk-T2 > IT-Ops-Admins > Domain Admins (nested admin group chain)
    - svc-sql: service account in that chain, with an SPN (Kerberoastable) and a password that never expires
    - jdoe: user without Kerberos pre-authentication (AS-REP roastable)
    - SRV-APP01: computer object with unconstrained delegation (no VM needed)
    Never run this outside an isolated test domain.
.PARAMETER OuName
    Name of the OU created under the domain root. Default: LabSeed.
.PARAMETER LogPath
    Folder for the transcript. Default: C:\Scripts\Logs.
.EXAMPLE
    .\New-AdLabMisconfig.ps1 -WhatIf
.EXAMPLE
    .\New-AdLabMisconfig.ps1
.NOTES
    Runs on : DC01 or an admin workstation with RSAT, Windows PowerShell 5.1 or 7
    Requires: ActiveDirectory module, Domain Admin rights
    Undo    : .\Remove-AdLabMisconfig.ps1, or restore the DC01 checkpoint
    Author  : Alex
    Version : 1.1 - 07/12/2026
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[\w-]+$')]
    [string]$OuName = 'LabSeed',

    [string]$LogPath = 'C:\Scripts\Logs'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

New-Item -ItemType Directory -Path $LogPath -Force -WhatIf:$false | Out-Null
$logFile = Join-Path $LogPath "New-AdLabMisconfig_$(Get-Date -Format 'yyyyMMdd-HHmm').log"
Start-Transcript -Path $logFile -WhatIf:$false | Out-Null

try {
    $domain  = Get-ADDomain
    $dnsRoot = $domain.DNSRoot
    $ouPath  = "OU=$OuName,$($domain.DistinguishedName)"
    $daSid   = "$($domain.DomainSID.Value)-512"   # Domain Admins in any language

    $labPwd = $null
    if (-not $WhatIfPreference) {
        $labPwd = Read-Host -Prompt 'Password for the seeded accounts' -AsSecureString
    }

    # 1. Isolated OU, so cleanup is one delete
    $ou = Get-ADOrganizationalUnit -LDAPFilter "(ou=$OuName)" -SearchBase $domain.DistinguishedName -SearchScope OneLevel
    if (-not $ou -and $PSCmdlet.ShouldProcess($ouPath, 'Create OU')) {
        New-ADOrganizationalUnit -Name $OuName -Path $domain.DistinguishedName -ProtectedFromAccidentalDeletion $false
    }

    # 2. Nested admin chain: Helpdesk-T2 > IT-Ops-Admins > Domain Admins
    foreach ($group in 'IT-Ops-Admins', 'Helpdesk-T2') {
        if (-not (Get-ADGroup -Filter "Name -eq '$group'") -and $PSCmdlet.ShouldProcess($group, 'Create group')) {
            New-ADGroup -Name $group -GroupScope Global -GroupCategory Security -Path $ouPath
        }
    }
    if ($PSCmdlet.ShouldProcess('Helpdesk-T2 > IT-Ops-Admins > Domain Admins', 'Nest groups')) {
        # Key command: puts the whole chain into Domain Admins
        Add-ADGroupMember -Identity $daSid -Members 'IT-Ops-Admins'
        Add-ADGroupMember -Identity 'IT-Ops-Admins' -Members 'Helpdesk-T2'
    }

    # 3. Over-permissioned service account with an SPN (Kerberoastable)
    if (-not (Get-ADUser -Filter "SamAccountName -eq 'svc-sql'") -and $PSCmdlet.ShouldProcess('svc-sql', 'Create service account with SPN')) {
        $svc = @{
            Name                  = 'svc-sql'
            SamAccountName        = 'svc-sql'
            UserPrincipalName     = "svc-sql@$dnsRoot"
            Path                  = $ouPath
            AccountPassword       = $labPwd
            Enabled               = $true
            PasswordNeverExpires  = $true
            ServicePrincipalNames = "MSSQLSvc/sql01.${dnsRoot}:1433"
        }
        New-ADUser @svc
    }
    if ($PSCmdlet.ShouldProcess('svc-sql', 'Add to Helpdesk-T2')) {
        Add-ADGroupMember -Identity 'Helpdesk-T2' -Members 'svc-sql'
    }

    # 4. User without Kerberos pre-authentication (AS-REP roastable)
    if (-not (Get-ADUser -Filter "SamAccountName -eq 'jdoe'") -and $PSCmdlet.ShouldProcess('jdoe', 'Create user')) {
        $user = @{
            Name              = 'jdoe'
            SamAccountName    = 'jdoe'
            UserPrincipalName = "jdoe@$dnsRoot"
            Path              = $ouPath
            AccountPassword   = $labPwd
            Enabled           = $true
        }
        New-ADUser @user
    }
    if ($PSCmdlet.ShouldProcess('jdoe', 'Turn off Kerberos pre-authentication')) {
        Set-ADAccountControl -Identity 'jdoe' -DoesNotRequirePreAuth $true
    }

    # 5. Unconstrained delegation on a non-DC computer object
    if (-not (Get-ADComputer -Filter "Name -eq 'SRV-APP01'") -and $PSCmdlet.ShouldProcess('SRV-APP01', 'Create computer with unconstrained delegation')) {
        $computer = @{
            Name                 = 'SRV-APP01'
            DNSHostName          = "srv-app01.$dnsRoot"
            Path                 = $ouPath
            Enabled              = $true
            TrustedForDelegation = $true
        }
        New-ADComputer @computer
    }

    if (-not $WhatIfPreference) {
        Write-Output "Seeded misconfigurations in $ouPath. Transcript: $logFile"
    }
}
catch {
    Write-Error "Seeding failed: $($_.Exception.Message)"
    throw
}
finally {
    # Windows PowerShell 5.1's Stop-Transcript has no -WhatIf, so clear the preference instead
    $WhatIfPreference = $false
    Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
}
