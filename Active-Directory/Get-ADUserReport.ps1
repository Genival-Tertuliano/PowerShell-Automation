<#
.SYNOPSIS
    Active Directory User Inventory Report.

.DESCRIPTION
    Retrieves Active Directory user information
    and exports the results to a CSV file.

.NOTES
    Author: Genival Tertuliano
    Version: 1.0.0
    Requires: Active Directory PowerShell Module (RSAT)

.EXAMPLE
    .\Get-ADUserReport.ps1

.EXAMPLE
    .\Get-ADUserReport.ps1 -SearchBase "DC=contoso,DC=com"
#>

[CmdletBinding()]
param (
    [string]$SearchBase,
    [string]$OutputPath = "C:\Temp\ADUserReport.csv",
    [string]$Server
)

try {
    Import-Module ActiveDirectory -ErrorAction Stop

    Write-Host "Starting Active Directory inventory..." `
        -ForegroundColor Cyan

    $Parameters = @{
        Filter = "*"
        Properties = @(
            "DisplayName",
            "EmailAddress",
            "Department",
            "Title",
            "Company",
            "LastLogonDate",
            "PasswordLastSet",
            "PasswordNeverExpires",
            "WhenCreated"
        )
        ErrorAction = "Stop"
    }

    if ($SearchBase) {
        $Parameters.SearchBase = $SearchBase
    }

    if ($Server) {
        $Parameters.Server = $Server
    }

    $Users = @(
        Get-ADUser @Parameters |
        Select-Object Name,
            DisplayName,
            SamAccountName,
            UserPrincipalName,
            EmailAddress,
            Enabled,
            Department,
            Title,
            Company,
            LastLogonDate,
            PasswordLastSet,
            PasswordNeverExpires,
            WhenCreated,
            DistinguishedName
    )

    $Directory = Split-Path $OutputPath -Parent

    if ($Directory -and -not (Test-Path $Directory)) {
        New-Item -Path $Directory `
            -ItemType Directory -Force `
            -ErrorAction Stop | Out-Null
    }

    $Users | Export-Csv -Path $OutputPath `
        -NoTypeInformation -Encoding UTF8 `
        -ErrorAction Stop

    Write-Host "Report generated successfully!" `
        -ForegroundColor Green

    Write-Host "Total users: $($Users.Count)"
    Write-Host "Enabled users: $(@($Users | Where-Object Enabled).Count)"
    Write-Host "Disabled users: $(@($Users | Where-Object { -not $_.Enabled }).Count)"
    Write-Host "Report location: $OutputPath"
}
catch {
    throw "Error: $($_.Exception.Message)"
}
