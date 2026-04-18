function Get-HVPoolSummary {
    <#
.SYNOPSIS
    Returns Horizon pool summaries (DesktopSummaryView) using optional filters.

.DESCRIPTION
    Thin wrapper over Find-HVPool that returns DesktopSummaryView objects.
    Supports name/displayName wildcard matching, equality filters for enabled,
    type, user assignment, provisioning state, and an early-exit MaxCount.

.PARAMETER HvServer
    Horizon View API connection object (from Connect-HVServer). Optional.

.PARAMETER Name
    Pool system name(s). Supports wildcards and multiple values.

.PARAMETER DisplayName
    Pool display name(s). Supports wildcards and multiple values.

.PARAMETER Enabled
    Filter by pool enablement (true/false). Nullable to omit filter.

.PARAMETER PoolType
    MANUAL | AUTOMATED | RDS.

.PARAMETER UserAssignment
    FLOATING | DEDICATED.

.PARAMETER ProvisioningEnabled
    Filter by provisioning enabled (true/false). Nullable to omit filter.

.PARAMETER MaxCount
    Early-exit limit. 0 means no limit.

.EXAMPLE
    Get-HVPoolSummary -DisplayName 'Win10*' -Enabled $true

.OUTPUTS
    System.Collections.Generic.List[object] (DesktopSummaryView)

.NOTES
    Author:   Soeren Kahr
    Version:  2.4
    Created:  2025-08-20
    Updated:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        [Parameter()]
        $HvServer = $null,

        [Parameter()]
        [string[]]$Name,

        [Parameter()]
        [string[]]$DisplayName,

        [Parameter()]
        [Nullable[bool]]$Enabled,

        [Parameter()]
        [ValidateSet('MANUAL', 'AUTOMATED', 'RDS')]
        [string]$PoolType = 'AUTOMATED',

        [Parameter()]
        [ValidateSet('FLOATING', 'DEDICATED')]
        [string]$UserAssignment = 'FLOATING',

        [Parameter()]
        [Nullable[bool]]$ProvisioningEnabled,

        [Parameter()]
        [ValidateRange(0, 100000)]
        [int]$MaxCount = 0
    )

    try {
        return Find-HVPool -HvServer $HvServer -Name $Name -DisplayName $DisplayName `
            -Enabled:$Enabled -PoolType $PoolType -UserAssignment $UserAssignment `
            -ProvisioningEnabled:$ProvisioningEnabled -MaxCount $MaxCount
    } catch {
        Write-LogMessage -Message "Get-HVPoolSummary: Find-HVPool failed: $($_.Exception.Message)" -Level 'FAIL'
        return
    }
}
