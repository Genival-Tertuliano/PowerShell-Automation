<#
.SYNOPSIS
    Active Directory Inactive Users Audit.

.DESCRIPTION
    Identifies potentially inactive Active Directory
    user accounts and exports a detailed CSV report
    for security auditing and identity governance.

.NOTES
    Author: Genival Tertuliano
    Version: 1.1.0
    Requires: Windows PowerShell 5.1 and RSAT
    Operation: Read-only Active Directory audit

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 30

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 60

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 90 -EnabledOnly

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 `
        -DaysInactive 90 `
        -Server "dc01.contoso.com" `
        -SearchBase "DC=contoso,DC=com"
#>

[CmdletBinding()]
param (

    [ValidateRange(1,3650)]
    [int]$DaysInactive = 90,

    [string]$OutputPath = "C:\Temp\ADInactiveUsers",

    [string]$SearchBase,

    [string]$Server,

    [switch]$EnabledOnly
)

$ErrorActionPreference = "Stop"

try {

    Import-Module ActiveDirectory

    $CurrentDate = Get-Date
    $CutoffDate = $CurrentDate.AddDays(-$DaysInactive)

    Write-Host "========================================" `
        -ForegroundColor Cyan

    Write-Host "ACTIVE DIRECTORY INACTIVE USERS AUDIT" `
        -ForegroundColor Cyan

    Write-Host "========================================"

    Write-Host "Inactivity threshold: $DaysInactive days"
    Write-Host "Cutoff date: $CutoffDate"

    $Parameters = @{
        Filter = "*"
        Properties = @(
            "DisplayName",
            "EmailAddress",
            "Department",
            "Company",
            "LastLogonDate",
            "PasswordLastSet",
            "WhenCreated",
            "Enabled"
        )
        ErrorAction = "Stop"
    }

    if ($SearchBase) {
        $Parameters.SearchBase = $SearchBase
    }

    if ($Server) {
        $Parameters.Server = $Server
    }

    # Retrieve Active Directory users

    $Users = @(Get-ADUser @Parameters)

    # Identify potentially inactive accounts

    $InactiveUsers = @(

        $Users | Where-Object {

            $IsInactive = (
                ($_.LastLogonDate -and
                 $_.LastLogonDate -le $CutoffDate) -or

                (-not $_.LastLogonDate -and
                 $_.WhenCreated -le $CutoffDate)
            )

            $IsInactive -and
            (-not $EnabledOnly -or $_.Enabled)

        } | Select-Object `
            Name,
            DisplayName,
            SamAccountName,
            UserPrincipalName,
            EmailAddress,
            Department,
            Company,
            Enabled,
            LastLogonDate,
            PasswordLastSet,
            WhenCreated,
            @{
                Name = "DaysInactive"
                Expression = {
                    if ($_.LastLogonDate) {
                        [math]::Floor(
                            ($CurrentDate -
                            $_.LastLogonDate).TotalDays
                        )
                    }
                    else {
                        $null
                    }
                }
            },
            @{
                Name = "AccountStatus"
                Expression = {
                    if ($_.Enabled) {
                        "Enabled"
                    }
                    else {
                        "Disabled"
                    }
                }
            },
            @{
                Name = "LogonStatus"
                Expression = {
                    if ($_.LastLogonDate) {
                        "Potentially inactive"
                    }
                    else {
                        "No replicated logon recorded"
                    }
                }
            },
            DistinguishedName
    )

    # Create report directory

    if (-not (Test-Path $OutputPath)) {

        New-Item -Path $OutputPath `
            -ItemType Directory `
            -Force | Out-Null
    }

    $Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

    $Report = Join-Path $OutputPath `
        "ADInactiveUsers-$DaysInactive-Days-$Timestamp.csv"

    # Export audit results

    if ($InactiveUsers.Count -gt 0) {

        $InactiveUsers |
            Export-Csv `
                -Path $Report `
                -NoTypeInformation `
                -Encoding UTF8

        Write-Host "Report generated successfully!" `
            -ForegroundColor Green

        Write-Host "Report location: $Report"

    }
    else {

        Write-Host "No matching inactive accounts found." `
            -ForegroundColor Yellow
    }

    # Generate audit summary

    $EnabledCount = @(
        $InactiveUsers | Where-Object Enabled
    ).Count

    $DisabledCount = @(
        $InactiveUsers |
            Where-Object { -not $_.Enabled }
    ).Count

    Write-Host ""
    Write-Host "========== AUDIT SUMMARY =========="

    Write-Host "Total users scanned: $($Users.Count)"
    Write-Host "Potentially inactive users: $($InactiveUsers.Count)"
    Write-Host "Enabled inactive accounts: $EnabledCount"
    Write-Host "Disabled inactive accounts: $DisabledCount"
    Write-Host "Audit completed: $(Get-Date)"

}
catch {

    throw "Inactive users audit failed: $($_.Exception.Message)"
}
