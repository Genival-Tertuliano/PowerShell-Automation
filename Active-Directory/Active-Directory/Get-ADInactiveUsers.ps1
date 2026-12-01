<#
.SYNOPSIS
    Active Directory Inactive Users Audit.

.DESCRIPTION
    Identifies inactive Active Directory user accounts
    based on a configurable inactivity period and
    exports the results to a CSV report.

.NOTES
    Author: Genival Tertuliano
    Version: 1.0.0
    Requires: Windows PowerShell 5.1 and RSAT
    Operation: Read-only Active Directory audit

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 30

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 60

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 90

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 90 -EnabledOnly

.EXAMPLE
    .\Get-ADInactiveUsers.ps1 -DaysInactive 90 `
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

    Write-Host "Active Directory Inactive Users Audit" `
        -ForegroundColor Cyan

    Write-Host "Inactivity threshold: $DaysInactive days"
    Write-Host "Cutoff date: $CutoffDate"

    $Parameters = @{
        Filter = "*"
        Properties = @(
            "DisplayName",
            "EmailAddress",
            "Department",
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

    $Users = @(Get-ADUser @Parameters)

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
            Enabled,
            LastLogonDate,
            PasswordLastSet,
            WhenCreated,
            @{
                Name = "DaysInactive"
                Expression = {
                    if ($_.LastLogonDate) {
                        [int](($CurrentDate -
                            $_.LastLogonDate).TotalDays)
                    }
                    else {
                        $null
                    }
                }
            },
            @{
                Name = "LogonStatus"
                Expression = {
                    if ($_.LastLogonDate) {
                        "Inactive"
                    }
                    else {
                        "No replicated logon recorded"
                    }
                }
            },
            DistinguishedName
    )

    if (-not (Test-Path $OutputPath)) {
        New-Item -Path $OutputPath `
            -ItemType Directory -Force |
            Out-Null
    }

    $Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

    $Report = Join-Path $OutputPath `
        "ADInactiveUsers-$DaysInactive-Days-$Timestamp.csv"

    if ($InactiveUsers.Count -gt 0) {

        $InactiveUsers | Export-Csv `
            -Path $Report `
            -NoTypeInformation `
            -Encoding UTF8

        Write-Host "Report generated successfully!" `
            -ForegroundColor Green

        Write-Host "Report location: $Report"

    }
    else {
        Write-Host "No inactive accounts found." `
            -ForegroundColor Yellow
    }

    Write-Host "Total users scanned: $($Users.Count)"
    Write-Host "Inactive users: $($InactiveUsers.Count)"

    Write-Host "Enabled inactive accounts: $(
        @($InactiveUsers |
        Where-Object Enabled).Count
    )"

    Write-Host "Disabled inactive accounts: $(
        @($InactiveUsers |
        Where-Object { -not $_.Enabled }).Count
    )"

}
catch {
    throw "Audit failed: $($_.Exception.Message)"
}
