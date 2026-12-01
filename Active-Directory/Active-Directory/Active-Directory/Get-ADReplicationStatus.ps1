<#
.SYNOPSIS
    Active Directory Replication Status Report.

.DESCRIPTION
    Monitors Active Directory replication health,
    replication partners, failures, and domain controllers.

    Generates CSV and TXT reports for infrastructure
    monitoring and troubleshooting.

.NOTES
    Author: Genival Tertuliano
    Version: 1.0.0
    Requires: Windows PowerShell 5.1 and RSAT
    Operation: Read-only Active Directory diagnostics

.EXAMPLE
    .\Get-ADReplicationStatus.ps1

.EXAMPLE
    .\Get-ADReplicationStatus.ps1 -OutputPath "C:\Reports"
#>

[CmdletBinding()]
param (
    [string]$OutputPath = "C:\Temp\ADReplication"
)

$ErrorActionPreference = "Stop"

try {

    Import-Module ActiveDirectory

    if (-not (Test-Path $OutputPath)) {
        New-Item -Path $OutputPath `
            -ItemType Directory -Force |
            Out-Null
    }

    $Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

    $SummaryReport = Join-Path $OutputPath `
        "ReplicationSummary-$Timestamp.txt"

    $PartnerReport = Join-Path $OutputPath `
        "ReplicationPartners-$Timestamp.csv"

    $FailureReport = Join-Path $OutputPath `
        "ReplicationFailures-$Timestamp.csv"

    $DCReport = Join-Path $OutputPath `
        "DomainControllers-$Timestamp.csv"

    Write-Host "Active Directory Replication Monitoring" `
        -ForegroundColor Cyan

    $Domain = Get-ADDomain

    Write-Host "Domain: $($Domain.DNSRoot)"

    # Discover domain controllers

    $DCs = @(Get-ADDomainController -Filter *)

    $DCs | Select-Object `
        HostName,
        Site,
        IPv4Address,
        OperatingSystem,
        IsGlobalCatalog,
        IsReadOnly |
        Export-Csv -Path $DCReport `
            -NoTypeInformation -Encoding UTF8

    # Collect replication partner metadata

    $Partners = @(
        Get-ADReplicationPartnerMetadata `
            -Target $Domain.DNSRoot `
            -Scope Domain |
            Select-Object `
                Server,
                Partner,
                Partition,
                LastReplicationAttempt,
                LastReplicationSuccess,
                LastReplicationResult,
                ConsecutiveReplicationFailures
    )

    $Partners | Export-Csv `
        -Path $PartnerReport `
        -NoTypeInformation -Encoding UTF8

    # Collect replication failures

    $Failures = @(
        Get-ADReplicationFailure `
            -Target $Domain.DNSRoot `
            -Scope Domain |
            Select-Object `
                Server,
                Partner,
                FirstFailureTime,
                FailureCount,
                LastError
    )

    if ($Failures.Count -gt 0) {

        $Failures | Export-Csv `
            -Path $FailureReport `
            -NoTypeInformation -Encoding UTF8
    }

    # Generate replication summary

    "ACTIVE DIRECTORY REPLICATION REPORT" |
        Out-File $SummaryReport -Encoding UTF8

    "Date: $(Get-Date)" |
        Out-File $SummaryReport -Append -Encoding UTF8

    "Domain: $($Domain.DNSRoot)" |
        Out-File $SummaryReport -Append -Encoding UTF8

    if (Get-Command repadmin.exe -ErrorAction SilentlyContinue) {

        "`nREPLICATION SUMMARY" |
            Out-File $SummaryReport -Append -Encoding UTF8

        & repadmin.exe /replsummary 2>&1 |
            Out-File $SummaryReport -Append -Encoding UTF8

        $SummaryExitCode = $LASTEXITCODE

        "`nREPADMIN summary exit code: $SummaryExitCode" |
            Out-File $SummaryReport -Append -Encoding UTF8

        "`nREPLICATION DETAILS" |
            Out-File $SummaryReport -Append -Encoding UTF8

        & repadmin.exe /showrepl * 2>&1 |
            Out-File $SummaryReport -Append -Encoding UTF8

        $DetailsExitCode = $LASTEXITCODE

        "`nREPADMIN details exit code: $DetailsExitCode" |
            Out-File $SummaryReport -Append -Encoding UTF8
    }
    else {
        Write-Warning "REPADMIN is not installed."
    }

    $FailedPartners = @(
        $Partners | Where-Object {
            $_.ConsecutiveReplicationFailures -gt 0 -or
            $_.LastReplicationResult -ne 0
        }
    )

    Write-Host ""
    Write-Host "========== REPLICATION SUMMARY =========="

    Write-Host "Domain controllers: $($DCs.Count)"
    Write-Host "Replication partner records: $($Partners.Count)"
    Write-Host "Failed partner records: $($FailedPartners.Count)"
    Write-Host "Replication failure records: $($Failures.Count)"

    if ($Failures.Count -gt 0 -or
        $FailedPartners.Count -gt 0) {

        Write-Warning "Replication issues detected."
    }
    elseif ($Partners.Count -eq 0) {

        Write-Warning "No replication partner records returned."
    }
    else {

        Write-Host "No failures detected in collected metadata." `
            -ForegroundColor Green
    }

    Write-Host "Reports saved to: $OutputPath"

}
catch {
    throw "Replication monitoring failed: $($_.Exception.Message)"
}
