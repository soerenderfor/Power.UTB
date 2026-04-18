function Get-SimplePing {
    <#
.SYNOPSIS
    Tests if one or more hosts are reachable via ICMP ping.

.DESCRIPTION
    This function checks reachability of one or more hosts using the Test-Connection cmdlet.
    It supports pipeline input and returns an object with the host and its reachability status.

.PARAMETER InputObject
    One or more hostnames or IP addresses to test.

.EXAMPLE
    Get-SimplePing -InputObject "host.domain.com"

.EXAMPLE
    "host1", "host2" | Get-SimplePing

.NOTES
    Author:         Soeren Kahr
    Version:        1.6
    Created:        2024-06-30
    Last Modified:  2025-08-11
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [string]$InputObject
    )

    process {
        $reachable = $false
        try {
            $reachable = Test-Connection -ComputerName $InputObject -Quiet -Count 3 -ErrorAction Stop
        } catch {
            Write-Verbose "Failed to ping '$InputObject': $($_.Exception.Message)"
        }

        [PSCustomObject]@{
            Host      = $InputObject
            Reachable = $reachable
        }
    }
}
