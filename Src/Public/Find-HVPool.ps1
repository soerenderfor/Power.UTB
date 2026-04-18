function Find-HVPool {
    <#
.SYNOPSIS
    Finds Horizon desktop pools (DesktopSummaryView) using the View API.

.DESCRIPTION
    This function builds a QueryDefinition against the Horizon View API entity
    `DesktopSummaryView` and applies optional filters such as pool name,
    display name, type, user assignment, enabled/provisioning state.
    It supports wildcards (*, ?) on name/displayName, with server-side LIKE filters
    when available, or client-side -like fallback when not supported.

    Results are retrieved in pages via QueryService and concatenated into a
    System.Collections.Generic.List[object]. This ensures predictable output
    and avoids PowerShell array performance issues.

.PARAMETER HvServer
    Horizon View API connection object (from Connect-HVServer).
    If omitted, defaults to the first element of global:DefaultHVServers.

.PARAMETER Name
    Pool system name(s) (base.name). Supports multiple values and wildcards.

.PARAMETER DisplayName
    Pool display name(s) (desktopSummaryData.displayName). Supports multiple
    values and wildcards.

.PARAMETER Enabled
    Boolean flag to filter pools by enablement state (base.enabled).
    Nullable so the filter can be omitted.

.PARAMETER PoolType
    Pool type: MANUAL, AUTOMATED, RDS.

.PARAMETER UserAssignment
    User assignment: FLOATING or DEDICATED.

.PARAMETER ProvisioningEnabled
    Boolean flag to filter pools by provisioning state
    (desktopSummaryData.provisioningEnabled). Nullable so the filter can be omitted.

.PARAMETER MaxCount
    Optional early-exit limit. Stops returning results after this number
    of matches. Set to 0 (default) for no limit.

.EXAMPLE
    # Find all automated floating pools
    Find-HVPool -PoolType AUTOMATED -UserAssignment FLOATING

.EXAMPLE
    # Find all pools whose display name starts with "Win10"
    Find-HVPool -DisplayName 'Win10*'

.OUTPUTS
    System.Collections.Generic.List[object]
    Each object is a DesktopSummaryView returned from the Horizon View API.

.NOTES
    - Uses QueryService_Create / QueryService_GetNext with safe cleanup.
    - Falls back to client-side wildcard matching when LIKE is unsupported.
    - Always returns a .NET List (may be empty), never $null.

    Author:         Soeren Kahr
    Version:        2.2
    Created:        2025-08-20
    Last Modified:  2025-09-01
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

    # Initialize predictable return container
    $out = [System.Collections.Generic.List[object]]::new()

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Find-HVPool: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Normalize input (remove empty/whitespace)
    $names = if ($Name) { $Name | Where-Object { $_ -and $_.Trim() -ne '' } } else { @() }
    $dispNames = if ($DisplayName) { $DisplayName | Where-Object { $_ -and $_.Trim() -ne '' } } else { @() }

    # Detect wildcards
    $nameHasWild = ($names | Where-Object { $_ -match '[\*\?]' }).Count -gt 0
    $dnameHasWild = ($dispNames | Where-Object { $_ -match '[\*\?]' }).Count -gt 0

    # Create QueryDefinition
    $qSvc = [VMware.Hv.QueryServiceService]::new()
    $qDef = [VMware.Hv.QueryDefinition]::new()
    $qDef.queryEntityType = 'DesktopSummaryView'

    # Collect AND-filters
    $andFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()

    # Build Name filters (server-side if possible)
    if ($names.Count -gt 0) {
        $orParts = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        $likeSupported = $true
        try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $likeSupported = $false }

        foreach ($n in $names) {
            if ($n -match '[\*\?]' -and $likeSupported) {
                $lk = [VMware.Hv.QueryFilterLike]::new()
                $lk.memberName = 'base.name'
                $lk.value = $n
                [void]$orParts.Add($lk)
            } else {
                $eq = [VMware.Hv.QueryFilterEquals]::new()
                $eq.memberName = 'base.name'
                $eq.value = $n
                [void]$orParts.Add($eq)
            }
        }
        if ($orParts.Count -gt 0) {
            $or = [VMware.Hv.QueryFilterOr]::new()
            $or.filters = $orParts.ToArray()
            [void]$andFilters.Add($or)
        }
    }

    # Build DisplayName filters
    if ($dispNames.Count -gt 0) {
        $orParts = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        $likeSupported = $true
        try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $likeSupported = $false }

        foreach ($dn in $dispNames) {
            if ($dn -match '[\*\?]' -and $likeSupported) {
                $lk = [VMware.Hv.QueryFilterLike]::new()
                $lk.memberName = 'desktopSummaryData.displayName'
                $lk.value = $dn
                [void]$orParts.Add($lk)
            } else {
                $eq = [VMware.Hv.QueryFilterEquals]::new()
                $eq.memberName = 'desktopSummaryData.displayName'
                $eq.value = $dn
                [void]$orParts.Add($eq)
            }
        }
        if ($orParts.Count -gt 0) {
            $or = [VMware.Hv.QueryFilterOr]::new()
            $or.filters = $orParts.ToArray()
            [void]$andFilters.Add($or)
        }
    }

    # Add simple boolean/equality filters
    if ($Enabled.HasValue) {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = 'base.enabled'
        $f.value = [bool]$Enabled.Value
        [void]$andFilters.Add($f)
    }
    if ($PoolType) {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = 'desktopSummaryData.type'
        $f.value = $PoolType
        [void]$andFilters.Add($f)
    }
    if ($UserAssignment) {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = 'desktopSummaryData.userAssignment'
        $f.value = $UserAssignment
        [void]$andFilters.Add($f)
    }
    if ($ProvisioningEnabled.HasValue) {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = 'desktopSummaryData.provisioningEnabled'
        $f.value = [bool]$ProvisioningEnabled.Value
        [void]$andFilters.Add($f)
    }

    # Attach AND filter if any filters defined
    if ($andFilters.Count -gt 0) {
        $and = [VMware.Hv.QueryFilterAnd]::new()
        $and.filters = $andFilters.ToArray()
        $qDef.filter = $and
    }

    # Query execution + pagination
    $qr = $null
    $useClientSideName = $false
    $useClientSideDname = $false

    # Mark client-side fallback if LIKE not supported
    if ($nameHasWild) { try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $useClientSideName = $true } }
    if ($dnameHasWild) { try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $useClientSideDname = $true } }

    try {
        $qr = $qSvc.QueryService_Create($hvServices, $qDef)
        $getNext = $false
        $stopAll = $false

        do {
            if ($stopAll) { break }
            if ($getNext -and $qr -and $qr.id) {
                $qr = $qSvc.QueryService_GetNext($hvServices, $qr.id)
            }

            $page = @()
            if ($qr -and $qr.results) { $page = @($qr.results) }

            if ($page.Count -gt 0) {
                $filtered = $page

                # Client-side wildcard filtering if needed
                if ($useClientSideName -and $names.Count -gt 0) {
                    $filtered = $filtered | Where-Object {
                        $n = $_.base.name
                        foreach ($p in $names) { if ($p -match '[\*\?]' -and $n -like $p) { return $true } }
                        $false
                    }
                }
                if ($useClientSideDname -and $dispNames.Count -gt 0) {
                    $filtered = $filtered | Where-Object {
                        $dn = $_.desktopSummaryData.displayName
                        foreach ($p in $dispNames) { if ($p -match '[\*\?]' -and $dn -like $p) { return $true } }
                        $false
                    }
                }

                foreach ($r in $filtered) {
                    [void]$out.Add($r)
                    if ($MaxCount -gt 0 -and $out.Count -ge $MaxCount) { $stopAll = $true; break }
                }
            }

            $getNext = $true
            $rem = 0
            if ($qr -and $null -ne $qr.remainingCount) { $rem = [int]$qr.remainingCount }
        } while ($qr -and $rem -gt 0 -and (-not $stopAll))
    } catch {
        Write-LogMessage -Message "Find-HVPool: query failed: $($_.Exception.Message)" -Level 'FAIL'
    } finally {
        try { if ($qr -and $qr.id) { $qSvc.QueryService_Delete($hvServices, $qr.id) } } catch {}
    }

    return $out
}
