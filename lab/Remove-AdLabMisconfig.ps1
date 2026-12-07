<#
.SYNOPSIS
    Removes everything New-AdLabMisconfig.ps1 created. LAB ONLY.
.DESCRIPTION
    Exports the seeded objects to CSV, takes IT-Ops-Admins out of Domain Admins,
    then deletes the seed OU and everything in it.
.PARAMETER OuName
    Name of the seed OU under the domain root. Default: LabSeed.
.PARAMETER LogPath
    Folder for the transcript and the before-state CSV. Default: C:\Scripts\Logs.
.EXAMPLE
    .\Remove-AdLabMisconfig.ps1 -WhatIf
.EXAMPLE
    .\Remove-AdLabMisconfig.ps1
.NOTES
    Runs on : DC01 or an admin workstation with RSAT, Windows PowerShell 5.1 or 7
    Requires: ActiveDirectory module, Domain Admin rights
    Author  : Alex
    Version : 1.1 - 07/12/2026
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^[\w-]+$')]
    [string]$OuName = 'LabSeed',

    [string]$LogPath = 'C:\Scripts\Logs'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
New-Item -ItemType Directory -Path $LogPath -Force -WhatIf:$false | Out-Null
Start-Transcript -Path (Join-Path $LogPath "Remove-AdLabMisconfig_$stamp.log") -WhatIf:$false | Out-Null

try {
    $domain = Get-ADDomain
    $ouPath = "OU=$OuName,$($domain.DistinguishedName)"
    $daSid  = "$($domain.DomainSID.Value)-512"

    $ou = Get-ADOrganizationalUnit -LDAPFilter "(ou=$OuName)" -SearchBase $domain.DistinguishedName -SearchScope OneLevel

    # Before state, for the record
    if ($ou -and -not $WhatIfPreference) {
        $csv = Join-Path $LogPath "Remove-AdLabMisconfig_before_$stamp.csv"
        Get-ADObject -SearchBase $ouPath -Filter * -Properties memberOf, servicePrincipalName, userAccountControl |
            Select-Object Name, ObjectClass, DistinguishedName,
                @{ Name = 'MemberOf'; Expression = { $_.memberOf -join ';' } },
                @{ Name = 'SPN'; Expression = { $_.servicePrincipalName -join ';' } },
                userAccountControl |
            Export-Csv -Path $csv -NoTypeInformation
    }

    # Key command: take the chain out of Domain Admins first
    $inDa = Get-ADGroupMember -Identity $daSid | Where-Object SamAccountName -eq 'IT-Ops-Admins'
    if ($inDa -and $PSCmdlet.ShouldProcess('Domain Admins', 'Remove IT-Ops-Admins')) {
        Remove-ADGroupMember -Identity $daSid -Members 'IT-Ops-Admins' -Confirm:$false
    }

    if (-not $ou) {
        Write-Output "OU $ouPath not found. Nothing to delete."
    }
    elseif ($PSCmdlet.ShouldProcess($ouPath, 'Delete OU and everything in it')) {
        Remove-ADOrganizationalUnit -Identity $ouPath -Recursive -Confirm:$false
        Write-Output "Deleted $ouPath. Before state: $csv"
    }
}
catch {
    Write-Error "Cleanup failed: $($_.Exception.Message)"
    throw
}
finally {
    # Windows PowerShell 5.1's Stop-Transcript has no -WhatIf, so clear the preference instead
    $WhatIfPreference = $false
    Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
}
