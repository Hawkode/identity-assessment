#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.7.1' }

# Offline tests for the lab scripts. AD cmdlets are mocked, so no domain is needed.
# On machines without RSAT, stub functions stand in for the AD cmdlets so Pester can mock them.

BeforeAll {
    $script:LabDir = Join-Path (Join-Path $PSScriptRoot '..') 'lab'
    $script:Sid    = 'S-1-5-21-1111111111-2222222222-3333333333'

    $stubs = @{
        'Get-ADDomain'                = 'param()'
        'Get-ADOrganizationalUnit'    = 'param($LDAPFilter, $SearchBase, $SearchScope, $Filter, $Identity)'
        'New-ADOrganizationalUnit'    = 'param($Name, $Path, $ProtectedFromAccidentalDeletion)'
        'Remove-ADOrganizationalUnit' = 'param($Identity, [switch]$Recursive)'
        'Get-ADGroup'                 = 'param($Filter, $Identity)'
        'New-ADGroup'                 = 'param($Name, $GroupScope, $GroupCategory, $Path)'
        'Get-ADGroupMember'           = 'param($Identity, [switch]$Recursive)'
        'Add-ADGroupMember'           = 'param($Identity, $Members)'
        'Remove-ADGroupMember'        = 'param($Identity, $Members)'
        'Get-ADUser'                  = 'param($Filter, $Identity, $Properties)'
        'New-ADUser'                  = 'param($Name, $SamAccountName, $UserPrincipalName, $Path, $AccountPassword, $Enabled, $PasswordNeverExpires, $ServicePrincipalNames)'
        'Set-ADAccountControl'        = 'param($Identity, $DoesNotRequirePreAuth)'
        'Get-ADComputer'              = 'param($Filter, $Identity)'
        'New-ADComputer'              = 'param($Name, $DNSHostName, $Path, $Enabled, $TrustedForDelegation)'
        'Get-ADObject'                = 'param($SearchBase, $Filter, $Properties)'
    }
    foreach ($name in $stubs.Keys) {
        if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
            $body = "[CmdletBinding(SupportsShouldProcess)] $($stubs[$name])"
            Set-Item -Path "function:global:$name" -Value ([scriptblock]::Create($body))
        }
    }
}

Describe 'New-AdLabMisconfig.ps1' {
    BeforeAll {
        $script:Seed = Join-Path $LabDir 'New-AdLabMisconfig.ps1'

        Mock Import-Module {} -ParameterFilter { $Name -eq 'ActiveDirectory' }
        Mock Start-Transcript {}
        Mock Stop-Transcript {}
        Mock Read-Host { New-Object System.Security.SecureString }
        Mock Get-ADDomain {
            [pscustomobject]@{
                DNSRoot           = 'contoso.com'
                DistinguishedName = 'DC=contoso,DC=com'
                DomainSID         = [pscustomobject]@{ Value = $Sid }
            }
        }

        # Empty domain: nothing seeded yet
        Mock Get-ADOrganizationalUnit {}
        Mock Get-ADGroup {}
        Mock Get-ADUser {}
        Mock Get-ADComputer {}

        Mock New-ADOrganizationalUnit {}
        Mock New-ADGroup {}
        Mock New-ADUser {}
        Mock New-ADComputer {}
        Mock Add-ADGroupMember {}
        Mock Set-ADAccountControl {}
    }

    Context 'Empty domain' {
        It 'changes nothing and asks for no password with -WhatIf' {
            & $Seed -LogPath $TestDrive -WhatIf

            Should -Invoke New-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke New-ADGroup -Times 0 -Exactly
            Should -Invoke New-ADUser -Times 0 -Exactly
            Should -Invoke New-ADComputer -Times 0 -Exactly
            Should -Invoke Add-ADGroupMember -Times 0 -Exactly
            Should -Invoke Set-ADAccountControl -Times 0 -Exactly
            Should -Invoke Read-Host -Times 0 -Exactly
            Should -Invoke Stop-Transcript -Times 1 -Exactly
        }

        It 'creates the OU, two groups, two users and one computer' {
            & $Seed -LogPath $TestDrive

            Should -Invoke New-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter { $Name -eq 'LabSeed' }
            Should -Invoke New-ADGroup -Times 2 -Exactly
            Should -Invoke New-ADUser -Times 2 -Exactly
            Should -Invoke New-ADComputer -Times 1 -Exactly
        }

        It 'nests IT-Ops-Admins into Domain Admins by well-known SID' {
            & $Seed -LogPath $TestDrive

            Should -Invoke Add-ADGroupMember -Times 1 -Exactly -ParameterFilter {
                $Identity -eq "$Sid-512" -and $Members -eq 'IT-Ops-Admins'
            }
            Should -Invoke Add-ADGroupMember -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'IT-Ops-Admins' -and $Members -eq 'Helpdesk-T2'
            }
        }

        It 'creates svc-sql with a valid SPN and adds it to the chain' {
            & $Seed -LogPath $TestDrive

            Should -Invoke New-ADUser -Times 1 -Exactly -ParameterFilter {
                $SamAccountName -eq 'svc-sql' -and
                $ServicePrincipalNames -eq 'MSSQLSvc/sql01.contoso.com:1433' -and
                $PasswordNeverExpires -eq $true
            }
            Should -Invoke Add-ADGroupMember -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'Helpdesk-T2' -and $Members -eq 'svc-sql'
            }
        }

        It 'turns off Kerberos pre-authentication for jdoe' {
            & $Seed -LogPath $TestDrive

            Should -Invoke Set-ADAccountControl -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'jdoe' -and $DoesNotRequirePreAuth -eq $true
            }
        }

        It 'sets unconstrained delegation on SRV-APP01' {
            & $Seed -LogPath $TestDrive

            Should -Invoke New-ADComputer -Times 1 -Exactly -ParameterFilter {
                $Name -eq 'SRV-APP01' -and $TrustedForDelegation -eq $true
            }
        }
    }

    Context 'Already seeded' {
        BeforeAll {
            Mock Get-ADOrganizationalUnit { [pscustomobject]@{ Name = 'LabSeed' } }
            Mock Get-ADGroup { [pscustomobject]@{ Name = 'existing' } }
            Mock Get-ADUser { [pscustomobject]@{ SamAccountName = 'existing' } }
            Mock Get-ADComputer { [pscustomobject]@{ Name = 'SRV-APP01' } }
        }

        It 'creates no duplicate objects on a second run' {
            & $Seed -LogPath $TestDrive

            Should -Invoke New-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke New-ADGroup -Times 0 -Exactly
            Should -Invoke New-ADUser -Times 0 -Exactly
            Should -Invoke New-ADComputer -Times 0 -Exactly
        }
    }
}

Describe 'Remove-AdLabMisconfig.ps1' {
    BeforeAll {
        $script:Remove = Join-Path $LabDir 'Remove-AdLabMisconfig.ps1'

        Mock Import-Module {} -ParameterFilter { $Name -eq 'ActiveDirectory' }
        Mock Start-Transcript {}
        Mock Stop-Transcript {}
        Mock Export-Csv {}
        Mock Get-ADDomain {
            [pscustomobject]@{
                DNSRoot           = 'contoso.com'
                DistinguishedName = 'DC=contoso,DC=com'
                DomainSID         = [pscustomobject]@{ Value = $Sid }
            }
        }
        Mock Get-ADOrganizationalUnit { [pscustomobject]@{ Name = 'LabSeed' } }
        Mock Get-ADObject { [pscustomobject]@{ Name = 'svc-sql'; ObjectClass = 'user'; DistinguishedName = 'CN=svc-sql,OU=LabSeed,DC=contoso,DC=com' } }
        Mock Get-ADGroupMember { [pscustomobject]@{ SamAccountName = 'IT-Ops-Admins' } }
        Mock Remove-ADGroupMember {}
        Mock Remove-ADOrganizationalUnit {}
    }

    Context 'Seeded domain' {
        It 'removes nothing with -WhatIf' {
            & $Remove -LogPath $TestDrive -WhatIf

            Should -Invoke Remove-ADGroupMember -Times 0 -Exactly
            Should -Invoke Remove-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke Export-Csv -Times 0 -Exactly
            Should -Invoke Stop-Transcript -Times 1 -Exactly
        }

        It 'takes IT-Ops-Admins out of Domain Admins and deletes the OU' {
            & $Remove -LogPath $TestDrive -Confirm:$false

            Should -Invoke Export-Csv -Times 1 -Exactly
            Should -Invoke Remove-ADGroupMember -Times 1 -Exactly -ParameterFilter {
                $Identity -eq "$Sid-512" -and $Members -eq 'IT-Ops-Admins'
            }
            Should -Invoke Remove-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'OU=LabSeed,DC=contoso,DC=com' -and $Recursive
            }
        }
    }

    Context 'Nothing seeded' {
        BeforeAll {
            Mock Get-ADOrganizationalUnit {}
            Mock Get-ADGroupMember {}
        }

        It 'deletes nothing when the OU is missing' {
            & $Remove -LogPath $TestDrive -Confirm:$false

            Should -Invoke Remove-ADGroupMember -Times 0 -Exactly
            Should -Invoke Remove-ADOrganizationalUnit -Times 0 -Exactly
        }
    }
}
