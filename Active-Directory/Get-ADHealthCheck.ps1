<#
.SYNOPSIS
    Active Directory Health Check.

.DESCRIPTION
    Performs Active Directory health diagnostics,
    replication checks, DNS validation, FSMO discovery
    and essential service monitoring.

.NOTES
    Author: Genival Tertuliano
    Version: 1.0.0
    Requires: Windows PowerShell 5.1 and RSAT

.EXAMPLE
    .\Get-ADHealthCheck.ps1

.EXAMPLE
    .\Get-ADHealthCheck.ps1 -OutputPath "C:\Reports"
#>

[CmdletBinding()]
param (
    [string]$OutputPath = "C:\Temp\ADHealthCheck"
)

$ErrorActionPreference = "Stop"

try {

    Import-Module ActiveDirectory

    if (-not (Test-Path $OutputPath)) {
        New-Item -Path $OutputPath `
            -ItemType Directory -Force | Out-Null
    }

    $Date = Get-Date -Format "yyyyMMdd-HHmmss"
    $Report = Join-Path $OutputPath "ADHealth-$Date.txt"

    function Write-Report {
        param ([string]$Message)

        $Message | Out-File `
            -FilePath $Report -Append -Encoding UTF8

        Write-Host $Message
    }

    Write-Report "========================================"
    Write-Report "ACTIVE DIRECTORY HEALTH CHECK"
    Write-Report "Date: $(Get-Date)"
    Write-Report "========================================"

    $Domain = Get-ADDomain
    $Forest = Get-ADForest

    Write-Report "`nDOMAIN INFORMATION"
    Write-Report "Domain: $($Domain.DNSRoot)"
    Write-Report "Forest: $($Forest.Name)"
    Write-Report "Domain Mode: $($Domain.DomainMode)"
    Write-Report "Forest Mode: $($Forest.ForestMode)"

    Write-Report "`nFSMO ROLES"

    Write-Report "PDC Emulator: $($Domain.PDCEmulator)"
    Write-Report "RID Master: $($Domain.RIDMaster)"
    Write-Report "Infrastructure Master: $($Domain.InfrastructureMaster)"
    Write-Report "Schema Master: $($Forest.SchemaMaster)"
    Write-Report "Domain Naming Master: $($Forest.DomainNamingMaster)"

    $DCs = Get-ADDomainController -Filter *

    foreach ($DC in $DCs) {

        $Server = $DC.HostName

        Write-Report "`n----------------------------------------"
        Write-Report "Domain Controller: $Server"
        Write-Report "Site: $($DC.Site)"
        Write-Report "IP Address: $($DC.IPv4Address)"
        Write-Report "Global Catalog: $($DC.IsGlobalCatalog)"

        Write-Report "`nDNS RESOLUTION"

        try {
            Resolve-DnsName -Name $Server |
                Out-String | Out-File $Report -Append
        }
        catch {
            Write-Report "DNS resolution failed: $_"
        }

        Write-Report "`nESSENTIAL SERVICES"

        try {
            Get-Service -ComputerName $Server `
                -Name NTDS,Netlogon,KDC,DFSR,W32Time |
                Select-Object Name,Status |
                Format-Table -AutoSize |
                Out-String |
                Out-File $Report -Append
        }
        catch {
            Write-Report "Service check failed: $_"
        }

        Write-Report "`nDCDIAG RESULTS"

        & dcdiag.exe "/s:$Server" /q 2>&1 |
            Out-File $Report -Append

        Write-Report "DCDIAG exit code: $LASTEXITCODE"
    }

    Write-Report "`nREPLICATION SUMMARY"

    & repadmin.exe /replsummary 2>&1 |
        Out-File $Report -Append

    Write-Report "`nREPLICATION DETAILS"

    & repadmin.exe /showrepl * 2>&1 |
        Out-File $Report -Append

    Write-Report "`nHealth check completed."
    Write-Report "Report saved to: $Report"

}
catch {
    Write-Error "Health check failed: $($_.Exception.Message)"
}
