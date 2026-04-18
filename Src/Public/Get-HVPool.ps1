function Get-HVPool {
    <#
.SYNOPSIS
    Gets full Horizon pool objects (DesktopInfo) by filters or from piped summaries.

.DESCRIPTION
    To fetch full pool details efficiently, this cmdlet either:
        - Resolves summaries via Find-HVPool using your filters, then batch-fetches DesktopInfo, or
        - Accepts pipeline input of objects that carry .Id (e.g., DesktopSummaryView) and fetches DesktopInfo.

    Uses Desktop_GetInfos for batch performance and falls back to per-id on error.
    Returns an empty array if nothing matches (never $null, never prompts).

.PARAMETER HvServer
    Horizon View API connection (from Connect-HVServer). Optional.

.PARAMETER Name
    Pool system name(s). Supports wildcards and multiple values.

.PARAMETER DisplayName
    Pool display name(s). Supports wildcards og multiple values.

.PARAMETER PoolName
    Backward-compatible alias for -Name (single value).

.PARAMETER PoolDisplayName
    Backward-compatible alias for -DisplayName (single value).

.PARAMETER Enabled
    Filter by pool enablement (true/false). Omit to not filter.

.PARAMETER PoolType
    MANUAL | AUTOMATED | RDS.

.PARAMETER UserAssignment
    FLOATING | DEDICATED.

.PARAMETER ProvisioningEnabled
    Filter on provisioning enabled (true/false). Omit to not filter.

.PARAMETER MaxCount
    Early-exit limit when resolving summaries. 0 means no limit. Default: 0.

.PARAMETER InputObject
    Pipeline input carrying .Id or .Base.Id (e.g., objects from Get-HVPoolSummary / Find-HVPool).

.EXAMPLE
    # Filtered fetch
    Get-HVPool -Name 'Win10*' -Enabled $true -UserAssignment FLOATING

.EXAMPLE
    # From summaries
    Get-HVPoolSummary -DisplayName 'W11*' | Get-HVPool

.OUTPUTS
    object[]  (DesktopInfo[])

.NOTES
    Author:   Soeren Kahr
    Version:  2.4
    Created:  2025-08-20
    Updated:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter()]
        $HvServer = $null,

        # Preferred names (multi-value capable)
        [Parameter()]
        [string[]]$Name,

        [Parameter()]
        [string[]]$DisplayName,

        # Back-compat single-value (mapped to Name/DisplayName)
        [Parameter()]
        [string]$PoolName,

        [Parameter()]
        [string]$PoolDisplayName,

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
        [int]$MaxCount = 0,

        [Parameter(ValueFromPipeline = $true)]
        [object[]]$InputObject
    )

    begin {
        # Normalize back-compat params into the modern ones
        if ($PoolName) { $Name = @($Name + $PoolName).Where({ $_ }) }
        if ($PoolDisplayName) { $DisplayName = @($DisplayName + $PoolDisplayName).Where({ $_ }) }

        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Get-HVPool: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }

        $ids = [System.Collections.Generic.List[object]]::new()
        $gotPipe = $false
        $resolved = $false
    }

    process {
        # Collect Ids from pipeline if provided
        if ($InputObject) {
            $gotPipe = $true
            foreach ($o in $InputObject) {
                if ($null -eq $o) { continue }
                try {
                    $id = $null
                    if ($o.PSObject.Properties.Name -contains 'Id') {
                        $id = $o.Id
                    } elseif ($o.PSObject.Properties.Name -contains 'Base' -and $o.Base `
                            -and $o.Base.PSObject.Properties.Name -contains 'Id') {
                        $id = $o.Base.Id
                    }
                    if ($id) { [void]$ids.Add($id) }
                } catch { }
            }
        }
    }

    end {
        # If no pipeline input, resolve summaries via Find-HVPool when filters were supplied
        if (-not $gotPipe) {
            $hasFilter = $PSBoundParameters.ContainsKey('Name') -or
            $PSBoundParameters.ContainsKey('DisplayName') -or
            $PSBoundParameters.ContainsKey('Enabled') -or
            $PSBoundParameters.ContainsKey('PoolType') -or
            $PSBoundParameters.ContainsKey('UserAssignment') -or
            $PSBoundParameters.ContainsKey('ProvisioningEnabled') -or
            $PSBoundParameters.ContainsKey('MaxCount')

            if ($hasFilter) {
                $resolved = $true
                try {
                    $summ = Find-HVPool -HvServer $HvServer `
                        -Name $Name -DisplayName $DisplayName `
                        -Enabled:$Enabled -PoolType $PoolType `
                        -UserAssignment $UserAssignment -ProvisioningEnabled:$ProvisioningEnabled `
                        -MaxCount $MaxCount
                    if ($summ -and $summ.Count -gt 0) {
                        foreach ($s in $summ) {
                            try { if ($s.Id) { [void]$ids.Add($s.Id) } } catch { }
                        }
                    }
                } catch {
                    Write-LogMessage -Message "Get-HVPool: Find-HVPool failed: $($_.Exception.Message)" -Level 'FAIL'
                }
            }
        }

        if ($ids.Count -eq 0) {
            if ($gotPipe -or $resolved) { return @() }
            Write-LogMessage -Message 'Get-HVPool: No filters or input. Provide filters or pipe summaries with Id.' -Level 'WARNING'
            return @()
        }

        # Fetch DesktopInfo (batch, then per-id fallback)
        $svc = [VMware.Hv.DesktopService]::new()
        try {
            return $svc.Desktop_GetInfos($hvServices, $ids.ToArray())
        } catch {
            Write-LogMessage -Message "Get-HVPool: batch fetch failed; falling back per-id: $($_.Exception.Message)" -Level 'FAIL'
            $out = [System.Collections.Generic.List[object]]::new()
            foreach ($id in $ids) {
                try { [void]$out.Add($svc.Desktop_Get($hvServices, $id)) } catch { }
            }
            return $out.ToArray()
        }
    }
}
