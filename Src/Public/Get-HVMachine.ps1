function Get-HVMachine {
    <#
.SYNOPSIS
    Gets full Horizon MachineInfo objects by filters or from piped summaries.

.DESCRIPTION
    To fetch full VM-details (MachineInfo) efficiently, this cmdlet either:
        - Resolves summaries via Find-HVMachine (MachineNamesView) using your filters, then batch-fetches MachineInfo, or
        - Accepts pipeline input of objects that carry .Id or .Base.Id (e.g., from Find-HVMachine / Get-HVMachineSummary)
        and fetches full MachineInfo for those Ids.

    Uses Machine_GetInfos for batch performance and falls back to per-id on error.
    Returns an empty array if nothing matches (never $null, never prompts).

.PARAMETER HvServer
    Horizon View API connection (from Connect-HVServer). Optional.

.PARAMETER PoolName
    Pool system name(s). Supports wildcards and multiple values.

.PARAMETER MachineName
    Machine display name(s). Supports wildcards og multiple values.

.PARAMETER DnsName
    Machine DNS name(s). Supports wildcards og multiple values.

.PARAMETER State
    BasicState filter (e.g., CONNECTED, DISCONNECTED, etc.). Omit to not filter.

.PARAMETER InputObject
    Pipeline input carrying .Id or .Base.Id (e.g., objects from Get-HVMachineSummary / Find-HVMachine).

.EXAMPLE
    # Filtered fetch
    Get-HVMachine -PoolName 'WIN10POOL' -State CONNECTED

.EXAMPLE
    # From summaries
    Find-HVMachine -PoolName 'WIN10POOL' -DnsName 'w10-*' | Get-HVMachine

.OUTPUTS
    object[]  (MachineInfo[])

.NOTES
    Author:         Soeren Kahr
    Version:        2.3
    Created:        2025-08-20
    Last Modified:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter()]
        $HvServer = $null,

        [Parameter()]
        [string]$PoolName,

        [Parameter()]
        [string]$MachineName,

        [Parameter()]
        [string]$DnsName,

        [Parameter()]
        [string]$State,

        [Parameter(ValueFromPipeline = $true)]
        [object[]]$InputObject
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Get-HVMachine: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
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
        # If no pipeline input, resolve summaries via Find-HVMachine when filters were supplied
        if (-not $gotPipe) {
            $hasFilter = $PSBoundParameters.ContainsKey('PoolName') -or
            $PSBoundParameters.ContainsKey('MachineName') -or
            $PSBoundParameters.ContainsKey('DnsName') -or
            $PSBoundParameters.ContainsKey('State')
            if ($hasFilter) {
                $resolved = $true
                try {
                    $summ = Find-HVMachine -HvServer $HvServer `
                        -PoolName $PoolName -MachineName $MachineName `
                        -DnsName $DnsName -State $State
                    if ($summ -and $summ.Count -gt 0) {
                        foreach ($s in $summ) {
                            try {
                                if ($s.Id) { [void]$ids.Add($s.Id) }
                                elseif ($s.Base -and $s.Base.Id) { [void]$ids.Add($s.Base.Id) }
                            } catch { }
                        }
                    }
                } catch {
                    Write-LogMessage -Message "Get-HVMachine: Find-HVMachine failed: $($_.Exception.Message)" -Level 'FAIL'
                }
            }
        }

        if ($ids.Count -eq 0) {
            if ($gotPipe -or $resolved) { return @() }
            Write-LogMessage -Message 'Get-HVMachine: No filters or input. Provide filters or pipe objects with Id.' -Level 'WARNING'
            return @()
        }

        # Fetch DesktopInfo (batch, then per-id fallback)
        $msvc = [VMware.Hv.MachineService]::new()
        try {
            return $msvc.Machine_GetInfos($hvServices, $ids.ToArray())
        } catch {
            Write-LogMessage -Message "Get-HVMachine: batch fetch failed; falling back per-id: $($_.Exception.Message)" -Level 'FAIL'
            $out = [System.Collections.Generic.List[object]]::new()
            foreach ($id in $ids) {
                try { [void]$out.Add($msvc.Machine_Get($hvServices, $id)) } catch { }
            }
            return $out.ToArray()
        }
    }
}
