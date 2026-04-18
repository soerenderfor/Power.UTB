function Find-HVMachine {
    <#
.SYNOPSIS
    Finds Horizon machines by pool, name, DNS name, and/or state with safe pagination.

.DESCRIPTION
    Queries the Horizon View API (MachineNamesView) using QueryService.
    - Exact matches use QueryFilterEquals.
    - Wildcards (*, ?) attempt QueryFilterLike (server-side). If LIKE is unsupported in the environment,
        the function falls back to client-side -like filtering after paging.
    - You can pass multiple values for MachineName/DnsName/State; values are OR-combined within each field,
        and fields are AND-combined together.
    - PoolName is resolved to a DesktopId via Get-HVPoolSummary (case-insensitive).
    - Uses safe pagination and can early-exit with -MaxCount.

    Returns a .NET List[object] of MachineNamesView rows. Empty list if no matches.

.PARAMETER HvServer
    View API service object from Connect-HVServer. If omitted, the global default is used.

.PARAMETER PoolName
    Desktop pool name. Will be resolved to DesktopId before filtering.

.PARAMETER MachineName
    One or more patterns for Base.Name.
    Exact matches use Equals; wildcards (*, ?) use LIKE or fallback client-side filtering.
    Multiple values are OR-combined.

.PARAMETER DnsName
    One or more patterns for Base.DnsName.
    Exact matches use Equals; wildcards (*, ?) use LIKE or fallback client-side filtering.
    Multiple values are OR-combined.

.PARAMETER State
    One or more exact values for Base.BasicState (e.g., AVAILABLE, MAINTENANCE, ERROR).
    Multiple values are OR-combined.

.PARAMETER MaxCount
    Maximum number of results to return (early-exit). Default 0 = no limit.

.PARAMETER Param
    Legacy hashtable input. Keys supported: HvServer, PoolName, MachineName, DnsName, State, MaxCount.
    Provided for backward compatibility with older scripts.

.OUTPUTS
    System.Collections.Generic.List[object]

.EXAMPLE
    # Find a single machine in pool "Accounting" with a wildcard name
    Find-HVMachine -PoolName 'Accounting' -MachineName 'ACC-W10-*' -MaxCount 1

.EXAMPLE
    # Find all machines by FQDN pattern and specific states
    Find-HVMachine -DnsName @('eu-vdi-??.corp.local','lab-*-01.corp.local') -State @('ERROR','MAINTENANCE')

.EXAMPLE
    # Legacy usage
    Find-HVMachine -Param @{ PoolName = 'Finance'; MachineName = 'FIN-VDI-01'; MaxCount = 1 }

.NOTES
    Author:   Soeren Kahr
    Version:  2.1
    Created:  2025-08-09
    Updated:  2025-09-01
#>
    [CmdletBinding(DefaultParameterSetName = 'Named')]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        # New, named parameters (preferred)
        [Parameter(ParameterSetName = 'Named')]
        $HvServer = $null,

        [Parameter(ParameterSetName = 'Named')]
        [string]$PoolName,

        [Parameter(ParameterSetName = 'Named')]
        [string[]]$MachineName,

        [Parameter(ParameterSetName = 'Named')]
        [string[]]$DnsName,

        [Parameter(ParameterSetName = 'Named')]
        [string[]]$State,

        [Parameter(ParameterSetName = 'Named')]
        [int]$MaxCount = 0,

        # Legacy hashtable parameter
        [Parameter(Mandatory = $true, ParameterSetName = 'Legacy')]
        [hashtable]$Param
    )

    # Legacy mapping -> named params
    if ($PSCmdlet.ParameterSetName -eq 'Legacy') {
        $HvServer = Get-ParameterValue -Hash $Param -Keys @('HvServer' , 'HVServer' , 'Server' , 'Services')
        $PoolName = Get-ParameterValue -Hash $Param -Keys @('PoolName' , 'poolName' , 'Desktop' , 'DesktopName')
        $MachineName = Get-ParameterValue -Hash $Param -Keys @('MachineName' , 'machineName' , 'Name')
        $DnsName = Get-ParameterValue -Hash $Param -Keys @('DnsName' , 'dnsName' , 'Fqdn' , 'FQDN')
        $State = Get-ParameterValue -Hash $Param -Keys @('State' , 'state' , 'BasicState' , 'basicState')

        if ($MachineName -isnot [array] -and $MachineName) { $MachineName = @($MachineName) }
        if ($DnsName -isnot [array] -and $DnsName) { $DnsName = @($DnsName) }
        if ($State -isnot [array] -and $State) { $State = @($State) }

        $max = Get-ParameterValue -Hash $Param -Keys @('MaxCount' , 'maxCount' , 'First')
        if ($max) { try { $MaxCount = [int]$max } catch {} }
    }

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Find-HVMachine: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Resolve pool -> DesktopId (optional)
    $desktopId = $null
    if ($PoolName -and $PoolName.Trim() -ne '') {
        try {
            $poolObj = Get-HVPoolSummary -PoolName $PoolName -HvServer $HvServer

            # If multiple, pick best case-insensitive exact match
            if ($poolObj -and $poolObj.Count -gt 1) {
                $poolObj = $poolObj | Where-Object {
                    ($_.NamesData -and $_.NamesData.DesktopName -ieq $PoolName) -or
                    ($_.Base -and $_.Base.Name -ieq $PoolName)
                } | Select-Object -First 1
            }

            if ($poolObj -and $poolObj.Id) {
                $desktopId = $poolObj.Id
            } else {
                Write-LogMessage -Message "Find-HVMachine: Pool '$PoolName' not resolved to a single Id (continuing without pool filter)." -Level 'INFO'
            }
        } catch {
            Write-LogMessage -Message "Find-HVMachine: Get-HVPoolSummary failed for '$PoolName' : $($_.Exception.Message)" -Level 'FAIL'
        }
    }

    # Build QueryDefinition (MachineNamesView)
    $querySvc = [VMware.Hv.QueryServiceService]::new()
    $qdef = [VMware.Hv.QueryDefinition]::new()
    $qdef.queryEntityType = 'MachineNamesView'

    # Normalize inputs; build AND of field groups, OR inside each group
    $andFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()

    if ($desktopId) {
        [void]$andFilters.Add((New-HvEqualsFilter -Member 'base.desktop' -Value $desktopId))
    }

    # MachineName filters
    $mn = @()
    if ($MachineName) { $mn = $MachineName | Where-Object { $_ -and $_.Trim() -ne '' } }
    $mnHasWild = $false
    if ($mn.Count -gt 0) {
        $mnFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        foreach ($pat in $mn) {
            if ($pat -match '[\*\?]') {
                $mnHasWild = $true
                try { [void]$mnFilters.Add((New-HvLikeFilter -Member 'base.name' -Pattern $pat)) } catch {}
            } else {
                [void]$mnFilters.Add((New-HvEqualsFilter -Member 'base.name' -Value $pat))
            }
        }
        if ($mnFilters.Count -gt 0) {
            $or = [VMware.Hv.QueryFilterOr]::new(); $or.filters = $mnFilters.ToArray()
            [void]$andFilters.Add($or)
        }
    }

    # DnsName filters
    $dn = @()
    if ($DnsName) { $dn = $DnsName | Where-Object { $_ -and $_.Trim() -ne '' } }
    $dnHasWild = $false
    if ($dn.Count -gt 0) {
        $dnFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        foreach ($pat in $dn) {
            if ($pat -match '[\*\?]') {
                $dnHasWild = $true
                try { [void]$dnFilters.Add((New-HvLikeFilter -Member 'base.dnsName' -Pattern $pat)) } catch {}
            } else {
                [void]$dnFilters.Add((New-HvEqualsFilter -Member 'base.dnsName' -Value $pat))
            }
        }
        if ($dnFilters.Count -gt 0) {
            $or = [VMware.Hv.QueryFilterOr]::new(); $or.filters = $dnFilters.ToArray()
            [void]$andFilters.Add($or)
        }
    }

    # State filters
    $st = @()
    if ($State) { $st = $State | Where-Object { $_ -and $_.Trim() -ne '' } }
    if ($st.Count -gt 0) {
        $stFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        foreach ($s in $st) { [void]$stFilters.Add((New-HvEqualsFilter -Member 'base.basicState' -Value $s.Trim())) }
        $or = [VMware.Hv.QueryFilterOr]::new(); $or.filters = $stFilters.ToArray()
        [void]$andFilters.Add($or)
    }

    if ($andFilters.Count -gt 0) {
        $and = [VMware.Hv.QueryFilterAnd]::new(); $and.filters = $andFilters.ToArray()
        $qdef.filter = $and
    }

    # Execute + paginate (with early-exit via MaxCount)
    $out = [System.Collections.Generic.List[object]]::new()
    $qr = $null
    $useClientSideMN = $false
    $useClientSideDN = $false

    try {
        $qr = $querySvc.QueryService_Create($hvServices, $qdef)
        $getNext = $false
        $stopAll = $false

        do {
            if ($stopAll) { break }

            if ($getNext -and $qr -and $qr.id) {
                $qr = $querySvc.QueryService_GetNext($hvServices, $qr.id)
            }

            $page = @()
            if ($qr -and $qr.results) { $page = @($qr.results) }

            if ($page.Count -gt 0) {
                $filtered = $page

                # If LIKE filters aren't supported at runtime (older brokers), fall back to client-side -like
                if ($mnHasWild -and $filtered.Count -gt 0) {
                    try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $useClientSideMN = $true }
                    if ($useClientSideMN -and $mn.Count -gt 0) {
                        $filtered = $filtered | Where-Object {
                            $n = $_.base.name
                            foreach ($p in $mn) { if ($n -like $p) { return $true } }
                            $false
                        }
                    }
                }
                if ($dnHasWild -and $filtered.Count -gt 0) {
                    try { $null = [VMware.Hv.QueryFilterLike]::new() } catch { $useClientSideDN = $true }
                    if ($useClientSideDN -and $dn.Count -gt 0) {
                        $filtered = $filtered | Where-Object {
                            $n = $_.base.dnsName
                            foreach ($p in $dn) { if ($n -like $p) { return $true } }
                            $false
                        }
                    }
                }

                foreach ($r in $filtered) {
                    $out.Add($r)
                    if ($MaxCount -gt 0 -and $out.Count -ge $MaxCount) {
                        $stopAll = $true
                        break
                    }
                }
            }

            $getNext = $true
            $remaining = 0
            if ($qr -and $null -ne $qr.remainingCount) { $remaining = [int]$qr.remainingCount }
        } while ($qr -and $remaining -gt 0)
    } catch {
        $msg = $_.Exception.Message

        # If the exception indicates LIKE is not supported, retry once without LIKE (client-side wildcard)
        if ($msg -match 'Like' -or $msg -match 'QueryFilterLike') {
            Write-LogMessage -Message 'Find-HVMachine: LIKE not supported - retrying with client-side wildcard.' -Level 'INFO'

            $useClientSideMN = ($mn | Where-Object { $_ -match '[\*\?]' }).Count -gt 0
            $useClientSideDN = ($dn | Where-Object { $_ -match '[\*\?]' }).Count -gt 0

            # Rebuild query with only Equals on server-side (pool/state)
            $qdef.filter = $null
            $and2 = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
            if ($desktopId) { [void]$and2.Add((New-HvEqualsFilter -Member 'base.desktop' -Value $desktopId)) }
            if ($st.Count -gt 0) {
                $stFilters2 = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
                foreach ($s in $st) { [void]$stFilters2.Add((New-HvEqualsFilter -Member 'base.basicState' -Value $s.Trim())) }
                $or2 = [VMware.Hv.QueryFilterOr]::new(); $or2.filters = $stFilters2.ToArray()
                [void]$and2.Add($or2)
            }
            if ($and2.Count -gt 0) {
                $andF = [VMware.Hv.QueryFilterAnd]::new(); $andF.filters = $and2.ToArray()
                $qdef.filter = $andF
            }

            try {
                $qr = $querySvc.QueryService_Create($hvServices, $qdef)
                $getNext = $false
                $stopAll = $false

                do {
                    if ($stopAll) { break }

                    if ($getNext -and $qr -and $qr.id) {
                        $qr = $querySvc.QueryService_GetNext($hvServices, $qr.id)
                    }

                    $page = @()
                    if ($qr -and $qr.results) { $page = @($qr.results) }

                    if ($page.Count -gt 0) {
                        $filtered = $page
                        if ($useClientSideMN -and $mn.Count -gt 0) {
                            $filtered = $filtered | Where-Object {
                                $n = $_.base.name
                                foreach ($p in $mn) { if ($n -like $p) { return $true } }
                                $false
                            }
                        }
                        if ($useClientSideDN -and $dn.Count -gt 0) {
                            $filtered = $filtered | Where-Object {
                                $n = $_.base.dnsName
                                foreach ($p in $dn) { if ($n -like $p) { return $true } }
                                $false
                            }
                        }
                        foreach ($r in $filtered) {
                            $out.Add($r)
                            if ($MaxCount -gt 0 -and $out.Count -ge $MaxCount) {
                                $stopAll = $true
                                break
                            }
                        }
                    }

                    $getNext = $true
                    $remaining = 0
                    if ($qr -and $null -ne $qr.remainingCount) { $remaining = [int]$qr.remainingCount }
                } while ($qr -and $remaining -gt 0)
            } catch {
                Write-LogMessage -Message "Find-HVMachine: fallback query failed: $($_.Exception.Message)" -Level 'FAIL'
            } finally {
                try { if ($qr -and $qr.id) { $querySvc.QueryService_Delete($hvServices, $qr.id) } } catch {}
            }

            return $out
        } else {
            Write-LogMessage -Message "Find-HVMachine: query failed: $msg" -Level 'FAIL'
        }
    } finally {
        try {
            if ($qr -and $qr.id) {
                $querySvc.QueryService_Delete($hvServices, $qr.id)
            }
        } catch {
            Write-LogMessage -Message "Find-HVMachine: QueryService_Delete failed: $($_.Exception.Message)" -Level 'FAIL'
        }
    }

    return $out
}
