function Remove-HVMachine {
    <#
.SYNOPSIS
    Removes one or more Horizon desktops by name, with optional delete-from-disk.

.DESCRIPTION
    Finds machines via QueryService (MachineNamesView), optionally forces session logoff with
    retries, and removes them using Machine_DeleteMachines. Supports -WhatIf/-Confirm and
    returns a list of result objects (Machine, Action, Status, Message). Null-safe throughout.

.PARAMETER MachineNames
    One or more Base.Name entries to remove. Mandatory.

.PARAMETER DeleteFromDisk
    When $true, also deletes underlying VM in vCenter (required for IC/LC). Default: $true.
    When $false, only removes from Horizon inventory (valid for full clones).

.PARAMETER HvServer
    View API service object from Connect-HVServer. If omitted, the global default is used.

.PARAMETER ForceLogoff
    If provided, controls whether to attempt forced logoff of active sessions before delete.
    If omitted, defaults to $true (forced logoff attempted).

.PARAMETER MaxLogoffRetries
    Max retry cycles while waiting for sessions to clear. Default: 10.

.PARAMETER RetryDelaySeconds
    Delay between retries. Default: 5.

.PARAMETER ArchivePersistentDisk
    Set to $true to archive persistent disks (if applicable). Default: $false.

.OUTPUTS
    System.Collections.Generic.List[psobject]
    (Machine, Action, Status, Message)

.EXAMPLE
    Remove-HVMachine -MachineNames 'LAX-WIN10-002','LAX-WIN10-003'

.EXAMPLE
    Remove-HVMachine -MachineNames 'ManualVM01' -DeleteFromDisk:$false -WhatIf

.NOTES
    Author:         Soeren Kahr
    Version:        1.6
    Created:        2025-08-13
    Last Modified:  2025-10-05
#>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    [OutputType([System.Collections.Generic.List[psobject]])]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
        [string[]]$MachineNames,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Delete VDI from datastore required for IC/LC. (Default: $true).')]
        [bool]$DeleteFromDisk = $true,

        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Forced logoff sessions before delete. (Default: $true).')]
        [bool]$ForceLogoff,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Max retries while waiting for sessions to clear. (Default: 10).')]
        [ValidateRange(1, 30)]
        [int]$MaxLogoffRetries = 10,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Delay between retries in seconds. (Default: 5).')]
        [ValidateRange(1, 30)]
        [int]$RetryDelaySeconds = 5,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Archive persistent disks if applicable. (Default: $false).')]
        [bool]$ArchivePersistentDisk = $false
    )

    begin {
        $results = [System.Collections.Generic.List[psobject]]::new()

        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Remove-HVMachine: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }

        # Normalize target names
        $targetNames = $MachineNames |
            Where-Object { $_ -and $_.Trim() -ne '' } |
            ForEach-Object { $_.Trim() } |
            Select-Object -Unique

        if (-not $targetNames -or $targetNames.Count -eq 0) {
            Write-LogMessage -Message 'Remove-HVMachine: No valid machine names provided.' -Level 'WARNING'
            return
        }

        # Build OR filter for base.name
        $qsvc = [VMware.Hv.QueryServiceService]::new()
        $qdef = [VMware.Hv.QueryDefinition]::new()
        $qdef.queryEntityType = 'MachineNamesView'

        $orFilters = [System.Collections.Generic.List[VMware.Hv.QueryFilter]]::new()
        foreach ($n in $targetNames) {
            $eq = [VMware.Hv.QueryFilterEquals]::new()
            $eq.memberName = 'base.name'
            $eq.value = $n
            [void]$orFilters.Add($eq)
        }
        $or = [VMware.Hv.QueryFilterOr]::new()
        $or.filters = $orFilters.ToArray()
        $qdef.filter = $or

        # Query (paged) -> collect MachineId list
        $qr = $null
        $ids = [System.Collections.Generic.List[VMware.Hv.MachineId]]::new()
        $resolvedNames = @()  # for ShouldProcess prompt/report

        try {
            $qr = $qsvc.QueryService_Create($hvServices, $qdef)
            $getNext = $false
            do {
                if ($getNext -and $qr -and $qr.id) {
                    $qr = $qsvc.QueryService_GetNext($hvServices, $qr.id)
                }

                if ($qr -and $qr.results) {
                    foreach ($r in @($qr.results)) {
                        if ($r.id) { [void]$ids.Add($r.id) }
                        try { if ($r.base -and $r.base.name) { $resolvedNames += $r.base.name } } catch {}
                    }
                } else {
                    Write-Verbose 'Remove-HVMachine: page returned no results.'
                }

                $getNext = $true
                $remaining = 0
                if ($qr -and $null -ne $qr.remainingCount) { $remaining = [int]$qr.remainingCount }
            } while ($qr -and $remaining -gt 0)
        } catch {
            Write-LogMessage -Message "Remove-HVMachine: query failed: $($_.Exception.Message)" -Level 'FAIL'
        } finally {
            try { if ($qr -and $qr.id) { $qsvc.QueryService_Delete($hvServices, $qr.id) } }
            catch { Write-LogMessage -Message "Remove-HVMachine: QueryService_Delete failed: $($_.Exception.Message)" -Level 'FAIL' }
        }

        # Handle not-found names
        $foundSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($rn in ($resolvedNames | Select-Object -Unique)) { [void]$foundSet.Add($rn) }
        foreach ($requested in $targetNames) {
            if (-not $foundSet.Contains($requested)) {
                $results.Add([pscustomobject]@{
                        Machine = $requested
                        Action  = if ($DeleteFromDisk) { 'DeleteFromDisk' } else { 'RemoveFromInventory' }
                        Status  = 'Not Found'
                        Message = 'No matching machine in Horizon.'
                    }
                )
            }
        }

        if ($ids.Count -eq 0) {
            return $results
        }

        # Resolve machine infos to examine sessions and get final display names
        $msvc = [VMware.Hv.MachineService]::new()
        $minfos = $null
        try { $minfos = $msvc.Machine_GetInfos($hvServices, $ids.ToArray()) }
        catch { Write-LogMessage -Message "Remove-HVMachine: Machine_GetInfos failed: $($_.Exception.Message)" -Level 'FAIL' }

        # Prepare machine-delete spec
        $delSpec = [VMware.Hv.MachineDeleteSpec]::new()
        $delSpec.DeleteFromDisk = $DeleteFromDisk
        $delSpec.ArchivePersistentDisk = $ArchivePersistentDisk

        $actionText = if ($DeleteFromDisk) { 'DeleteFromDisk' } else { 'RemoveFromInventory' }
        $promptNames = if ($minfos) { @($minfos.base.Name) } else { $resolvedNames }
        $promptDisplay = if ($promptNames) { ($promptNames -join ', ') } else { ($targetNames -join ', ') }

        # Confirm
        if (-not $PSCmdlet.ShouldProcess($promptDisplay, $actionText)) {
            foreach ($n in $promptNames) {
                $results.Add([pscustomobject]@{
                        Machine = $n
                        Action  = $actionText
                        Status  = 'Skipped'
                        Message = 'User declined (WhatIf/Confirm).'
                    }
                )
            }
            return $results
        }

        # Forced logoff (optional) - default to TRUE unless explicitly provided as $false
        $doLogoff = $true
        if ($PSBoundParameters.ContainsKey('ForceLogoff')) {
            $doLogoff = [bool]$ForceLogoff
        }

        if ($doLogoff -and $minfos) {
            try {
                $ssvc = [VMware.Hv.SessionService]::new()
                $attempt = 0
                do {
                    # Collect session IDs across all machines
                    $sessionIds = @()
                    foreach ($mi in @($minfos)) {
                        try {
                            if ($mi.base -and $mi.base.session -and $mi.base.session.id) {
                                foreach ($sid in @($mi.base.session)) { $sessionIds += $sid }
                            }
                        } catch {}
                    }

                    if ($sessionIds.Count -gt 0) {
                        Write-LogMessage -Message "Remove-HVMachine: forced logoff of $($sessionIds.Count) session(s)..." -Level 'INFO'
                        try {
                            $ssvc.Session_LogoffSessionsForced($hvServices, [VMware.Hv.SessionId[]]$sessionIds)
                        } catch {
                            Write-LogMessage -Message "Remove-HVMachine: forced logoff raised: $($_.Exception.Message) (will retry)" -Level 'FAIL'
                        }

                        Start-Sleep -Seconds $RetryDelaySeconds
                        try { $minfos = $msvc.Machine_GetInfos($hvServices, $ids.ToArray()) } catch {}
                    }

                    $attempt++
                } while (
                    ($minfos | Where-Object { $_.base.session -and $_.base.session.id }).Count -gt 0 -and
                    $attempt -le $MaxLogoffRetries
                )
            } catch {
                Write-LogMessage -Message "Remove-HVMachine: error during session logoff phase: $($_.Exception.Message)" -Level 'FAIL'
            }
        } else {
            Write-LogMessage -Message 'Remove-HVMachine: forced logoff disabled or no machine infos.' -Level 'INFO'
        }

        # Delete machines
        try {
            Write-LogMessage -Message "Remove-HVMachine: deleting $($ids.Count) machine(s): $promptDisplay" -Level 'INFO'
            $msvc.Machine_DeleteMachines($hvServices, $ids.ToArray(), $delSpec)
            foreach ($n in $promptNames) {
                $results.Add([pscustomobject]@{
                        Machine = $n
                        Action  = $actionText
                        Status  = 'Success'
                        Message = 'Delete command submitted.'
                    }
                )
            }
        } catch {
            $msg = $_.Exception.Message
            Write-LogMessage -Message "Remove-HVMachine: Machine_DeleteMachines failed: $msg" -Level 'FAIL'
            foreach ($n in $promptNames) {
                $results.Add([pscustomobject]@{
                        Machine = $n
                        Action  = $actionText
                        Status  = 'Error'
                        Message = $msg
                    }
                )
            }
        }

        return $results
    }

    process {
        # Intentionally no per-item work names handled in begin block.
    }

    end { }
}
