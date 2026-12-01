<#
.SYNOPSIS
    Active Directory Locked Accounts Audit.

.DESCRIPTION
    Identifies locked Active Directory user accounts
    and generates a detailed CSV report for security
    auditing and infrastructure troubleshooting.

.NOTES
    Author: Genival Tertuliano
    Version: 1.0.0
    Requires: Windows PowerShell 5.1 and RSAT
    Operation: Read-only Active Directory audit

.EXAMPLE
    .\Get-ADLockedUsers.ps1

.EXAMPLE
    .\Get-ADLockedUsers.ps1 -Server "dc01.contoso.com"

.EXAMPLE
    .\Get-ADLockedUsers.ps1 -OutputPath "C:\Reports"

.EXAMPLE
    .\Get-ADLockedUsers.ps1 -SearchBase "DC=contoso,DC=com"
#>

[CmdletBinding()]
param (
    [string]$OutputPath = "C:\Temp\ADLockedUsers",

    [string]$SearchBase,

    [string]$Server
)

$ErrorActionPreference = "Stop"

try {

    Import-Module ActiveDirectory

    Write-Host "Active Directory Locked Accounts Audit" `
        -ForegroundColor Cyan

    # Use the PDC Emulator by default

    if (-not $Server) {
        $Server = (Get-ADDomain).PDCEmulator
    }

    Write-Host "Domain controller: $Server"

    $SearchParameters = @{
        LockedOut   = $true
        UsersOnly   = $true
        Server      = $Server
        ErrorAction = "Stop"
    }

    if ($SearchBase) {
        $SearchParameters.SearchBase = $SearchBase
    }

    # Search for locked user accounts

    $LockedAccounts = @(
        Search-ADAccount @SearchParameters
    )

    # Retrieve detailed account information

    $ReportData = @(
        foreach ($Account in $LockedAccounts) {

            Get-ADUser `
                -Identity $Account.DistinguishedName `
                -Server $Server `
                -Properties DisplayName,
                    EmailAddress,
                    Department,
                    LockedOut,
                    AccountLockoutTime,
                    LastLogonDate,
                    PasswordLastSet,
                    BadLogonCount,
                    LastBadPasswordAttempt |
                Select-Object `
                    Name,
                    DisplayName,
                    SamAccountName,
                    UserPrincipalName,
                    EmailAddress,
                    Department,
                    Enabled,
                    LockedOut,
                    AccountLockoutTime,
                    LastLogonDate,
                    PasswordLastSet,
                    BadLogonCount,
                    LastBadPasswordAttempt,
                    DistinguishedName,
                    @{
                        Name = "QueriedDomainController"
                        Expression = { $Server }
                    }
        }
    )

    # Create report directory

    if (-not (Test-Path $OutputPath)) {

        New-Item -Path $OutputPath `
            -ItemType Directory `
            -Force | Out-Null
    }

    $Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

    $Report = Join-Path $OutputPath `
        "ADLockedUsers-$Timestamp.csv"

    # Export results

    if ($ReportData.Count -gt 0) {

        $ReportData | Export-Csv `
            -Path $Report `
            -NoTypeInformation `
            -Encoding UTF8

        Write-Host "Locked accounts detected!" `
            -ForegroundColor Yellow

        $ReportData |
            Format-Table SamAccountName,
                Enabled,
                AccountLockoutTime,
                BadLogonCount -AutoSize

        Write-Host "Report saved to: $Report"

    }
    else {

        Write-Host "No locked user accounts found." `
            -ForegroundColor Green
    }

    # Display audit summary

    Write-Host ""
    Write-Host "========== AUDIT SUMMARY =========="

    Write-Host "Domain controller: $Server"
    Write-Host "Locked accounts found: $($ReportData.Count)"
    Write-Host "Audit completed: $(Get-Date)"

}
catch {

    throw "Locked accounts audit failed: $($_.Exception.Message)"
}
