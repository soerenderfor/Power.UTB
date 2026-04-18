function Send-HVWarningMessageAndLogoff {
    <#
.SYNOPSIS
    Send a warning message to Horizon sessions and log them off, with optional VDI deletion and restart.

.DESCRIPTION
    This cmdlet sends a warning message to specified Horizon sessions, waits for a defined period,
    attempts to log them off, and if that fails, optionally deletes the associated VDI and restarts the session.
    It supports input by session ID or by passing session objects, and includes parameters for customizing the
    warning message, delays, and behavior on failure.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.PARAMETER SessionId
    Single session ID to target. This parameter is part of the 'ById' parameter set.

.PARAMETER SessionIds
    Array of session IDs to target. This parameter is part of the 'ById' parameter set.

.PARAMETER InputObject
    Array of session ID objects to target. This parameter is part of the 'ByObject' parameter set.

.PARAMETER UserName
    Optional username to associate with the session(s).
    Used for context/logging if not derivable from InputObject.

.PARAMETER VDIName
    Optional VDI DNS/name to associate with the session(s).
    Used for context/logging if not derivable from InputObject.

.PARAMETER ServiceMessage_Warning
    The warning message to send before logoff session(s). Default polite warning.

.PARAMETER WarnDelaySeconds
    Wait after sending the warning message before attempting to log off the session(s). Default is 120 seconds.

.PARAMETER RetryDelaySeconds
    Wait before retrying actions such as VDI deletion or session restart. Default is 15 seconds.

.PARAMETER UseForcedLogoff
    If $true, uses Session_LogoffSessionsForced else Session_LogoffSessions. Default is $false.

.PARAMETER DeleteVDIOnFail
    If $true and logoff fails, attempt to delete the associated VDI. Default is $true.

.PARAMETER DeleteFromDisk
    Will delete the VDI from the datastore. Required for Instant Clone / Linked Clone VMs. Default is $true.

.PARAMETER PassThru
    If set, returns detailed results per session processed
    PSCustomObject with SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

.EXAMPLE
    # Sends a warning message to the session with ID 'session-12345'
    # waits 60 seconds, attempts a forced logoff, and returns detailed results.

    Send-HVWarningMessageAndLogoff -SessionId 'session-12345' -WarnDelaySeconds 60 -UseForcedLogoff -PassThru

.EXAMPLE
    # Retrieves all sessions for user 'jdoe', sends a warning message, waits 30 seconds, attempts logoff,
    # deletes the VDI on failure, and returns detailed results.

    Get-HVSessionList | Where-Object { $_.Base.UserName -eq 'jdoe' } |
    Send-HVWarningMessageAndLogoff -WarnDelaySeconds 30 -DeleteVDIOnFail -PassThru

.EXAMPLE
    # Sends a warning message to all sessions idle for more than 120 minutes, waits 30 seconds, attempts logoff,
    # deletes the VDI on failure, and returns detailed results.

    Get-HVSessionList | Where-Object { $_.SessionData.IdleDuration -gt 120 } |
    Send-HVWarningMessageAndLogoff -WarnDelaySeconds 30 -DeleteVDIOnFail -PassThru

.EXAMPLE
    # Sends a warning message to all sessions in $sessions, waits 120 seconds, then attempts
    # to log off each session. If logoff fails, attempts to delete the VDI and finally restarts the session.

    $sessions | Send-HVWarningMessageAndLogoff -WarnDelaySeconds 120 -PassThru

.OUTPUTS
    String (overall)
    PSCustomObject: When -PassThru is used, returns one or more detailed objects with
    SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

.NOTES
    Author:         Soeren Kahr
    Version:        2.1.5
    Created:        2025-06-23
    Last Modified:  2025-10-05
#>
    [CmdletBinding(
        DefaultParameterSetName = 'ByObject',
        SupportsShouldProcess = $true,
        ConfirmImpact = 'None'
    )]
    [OutputType([System.Collections.Generic.List[object]])]
    [OutputType([string])]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        # --- ById set ---
        [Parameter(Mandatory, ParameterSetName = 'ById')]
        [ValidateNotNullOrEmpty()]
        $SessionId,

        [Parameter(Mandatory, ParameterSetName = 'ById',
            ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
        [Alias('Id' , 'Session')]
        [ValidateNotNullOrEmpty()]
        [object[]]$SessionIds,

        # --- ByObject set ---
        [Parameter(Mandatory, ParameterSetName = 'ByObject', ValueFromPipeline = $true)]
        [ValidateNotNull()]
        [object[]]$InputObject,

        # Optional overrides (used if not derivable from InputObject)
        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional username')]
        [ValidateLength(1, 63)]
        [string]$UserName,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional VDI name')]
        [ValidateLength(1, 255)]
        [string]$VDIName,

        # Behavior
        [Parameter(Mandatory = $false,
            HelpMessage = 'The actual message to send. Default polite warning.')]
        [Alias('Message')]
        [ValidateLength(0, 500)]
        [string]$ServiceMessage_Warning,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Seconds to wait after sending the warning message before log off. (Default: 120 seconds).')]
        [ValidateRange(5, 300)]
        [int]$WarnDelaySeconds = 120,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Seconds to wait before retrying actions. (Default: 15 seconds).')]
        [ValidateRange(1, 30)]
        [int]$RetryDelaySeconds = 15,

        [Parameter(Mandatory = $false,
            HelpMessage = 'If true, uses Session_LogoffSessionsForced else Session_LogoffSessions. (Default: $false).')]
        [bool]$UseForcedLogoff = $false,

        [Parameter(Mandatory = $false,
            HelpMessage = 'If true and logoff fails, attempt to delete the associated VDI. (Default: $true).')]
        [bool]$DeleteVDIOnFail = $true,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Delete VDI from datastore required for IC/LC. (Default: $true).')]
        [bool]$DeleteFromDisk = $true,

        # Output
        [Parameter(Mandatory = $false,
            HelpMessage = 'If specified, returns detailed results per session processed.')]
        [switch]$PassThru
    )

    begin {
        # Only prompt if -Confirm or -WhatIf is set
        $shouldPrompt = $PSBoundParameters.ContainsKey('Confirm') -or $WhatIfPreference

        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Send-HVWarningMessageAndLogoff: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            if ($PassThru) {
                return [pscustomobject]@{
                    Status = 'Disconnected'
                    Error  = 'No API connection'
                }
            }
            return
        }

        $sessionSvc = $null
        if ($hvServices.session) { $sessionSvc = $hvServices.session }
        elseif ($hvServices.Session) { $sessionSvc = $hvServices.Session }
        else {
            Write-LogMessage -Message 'Send-HVWarningMessageAndLogoff: Session service is null.' -Level 'ERROR'
            if ($PassThru) {
                return [pscustomobject]@{
                    Status = 'Disconnected'
                    Error  = 'No session service'
                }
            }
            return
        }

        # Normalize/truncate message (PS 5.1 safe)
        $ServiceMessage_Warning = $ServiceMessage_Warning.Trim()
        if ([string]::IsNullOrEmpty($ServiceMessage_Warning)) {
            $ServiceMessage_Warning = 'Your session has exceeded the allowed duration. Please save your work, you will be logged off shortly.'
        }

        # Truncate message if too long (Horizon API limitation)
        if ($ServiceMessage_Warning.Length -gt 500) {
            $ServiceMessage_Warning = $ServiceMessage_Warning.Substring(0, 497) + '...'
            Write-LogMessage -Message 'Send-HVWarningMessageAndLogoff: Message truncated to 500 characters due to API limitations' -Level 'INFO'
        }

        # Buckets (Lists for performance)
        $allSessionIds = [System.Collections.Generic.List[object]]::new()
        $validSessionIds = [System.Collections.Generic.List[VMware.Hv.SessionId]]::new()
        $ctxList = [System.Collections.Generic.List[hashtable]]::new() # @{ User=..; VDI=.. }
        $results = [System.Collections.Generic.List[pscustomobject]]::new()
    }

    process {
        if ($PSCmdlet.ParameterSetName -eq 'ById') {
            if ($PSBoundParameters.ContainsKey('SessionId')) { $allSessionIds.Add($SessionId); $ctxList.Add(@{ User = $UserName; VDI = $VDIName }) }
            if ($PSBoundParameters.ContainsKey('SessionIds')) {
                foreach ($x in $SessionIds) {
                    if ($null -ne $x) { $allSessionIds.Add($x); $ctxList.Add(@{ User = $UserName; VDI = $VDIName }) }
                }
            }
        } else {
            foreach ($obj in $InputObject) {
                if ($null -eq $obj) { continue }
                $allSessionIds.Add($obj)

                # Derive per-item context
                $u = $UserName
                if (-not $u) {
                    try {
                        if ($obj.PSObject.Properties.Name -contains 'UserName') { $u = $obj.UserName }
                        elseif ($obj.PSObject.Properties.Name -contains 'NamesData' -and $obj.NamesData) { $u = $obj.NamesData.UserName }
                        elseif ($obj.PSObject.Properties.Name -contains 'Base' -and $obj.Base) { $u = $obj.Base.UserName }
                    } catch {}
                }
                $m = $VDIName
                if (-not $m) {
                    try {
                        if ($obj.PSObject.Properties.Name -contains 'MachineOrRDSServerDNS') { $m = $obj.MachineOrRDSServerDNS }
                        elseif ($obj.PSObject.Properties.Name -contains 'Base' -and $obj.Base) { $m = $obj.Base.DnsName }
                        elseif ($obj.PSObject.Properties.Name -contains 'NamesData' -and $obj.NamesData) { $m = $obj.NamesData.MachineOrRDSServerDNS }
                    } catch {}
                }
                $ctxList.Add(@{ User = $u; VDI = $m })
            }
        }
    }

    end {
        if ($allSessionIds.Count -eq 0) {
            Write-LogMessage -Message 'Send-HVWarningMessageAndLogoff: No session IDs provided.' -Level 'WARNING'
            return
        }

        # Validate/normalize session IDs
        foreach ($id in $allSessionIds) {
            try {
                if ($id -is [VMware.Hv.SessionId]) {
                    $validSessionIds.Add($id)
                    continue
                }

                $raw = $null
                if ($id -and ($id.PSObject.Properties.Name -contains 'Id')) {
                    $raw = $id.Id
                } elseif ($id -and ($id.PSObject.Properties.Name -contains 'SessionId')) {
                    $raw = $id.SessionId
                }

                if ($raw -is [VMware.Hv.SessionId]) {
                    $validSessionIds.Add($raw)
                } elseif ($null -ne $raw) {
                    $validSessionIds.Add([VMware.Hv.SessionId]$raw)
                } else {
                    $validSessionIds.Add([VMware.Hv.SessionId]([string]$id))
                }
            } catch {
                Write-LogMessage -Message "Send-HVWarningMessageAndLogoff: Skipping invalid session ID payload: $($_.Exception.Message)" -Level 'FAIL'
            }
        }

        if ($validSessionIds.Count -eq 0) {
            Write-LogMessage -Message 'Send-HVWarningMessageAndLogoff: No valid session IDs after validation.' -Level 'WARNING'
            return
        }

        # Helper: build "target" text without +=
        function _mkTarget([VMware.Hv.SessionId]$sid, [hashtable]$ctx) {
            $bits = [System.Collections.Generic.List[string]]::new()
            if ($ctx.User) { [void]$bits.Add("User=$($ctx.User)") }
            if ($ctx.VDI) { [void]$bits.Add("VDI=$($ctx.VDI)") }
            if ($bits.Count -gt 0) {
                return "Session $sid ($($bits -join ', '))"
            }
            return "Session $sid"
        }

        # 1 Phase: WARN
        $toWarnIdx = [System.Collections.Generic.List[int]]::new()

        for ($i = 0; $i -lt $validSessionIds.Count; $i++) {
            $sid = $validSessionIds[$i]
            $ctx = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }

            $target = _mkTarget -sid $sid -ctx $ctx

            if ($shouldPrompt) {
                if (-not $PSCmdlet.ShouldProcess($target, 'Send warning message')) {
                    Write-LogMessage -Message ('Send-Warning: Skipped by ShouldProcess -> {0}' -f $target) -Level 'INFO'
                    if ($PassThru) {
                        $results.Add([pscustomobject]@{
                                SessionId = $sid
                                UserName  = $ctx.User
                                VDIName   = $ctx.VDI
                                Action    = 'Warn'
                                Status    = 'Skipped'
                                Message   = $ServiceMessage_Warning
                                Timestamp = Get-Date
                            }
                        )
                    }
                    continue
                }
            }

            $toWarnIdx.Add($i)
        }

        if ($toWarnIdx.Count -gt 0) {
            foreach ($i in $toWarnIdx) {
                $sid = $validSessionIds[$i]
                $ctx = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }
                $target = _mkTarget -sid $sid -ctx $ctx

                $warnOk = $false
                try {
                    # Common signature
                    $sessionSvc.Session_SendMessage($sid, 'ERROR', $ServiceMessage_Warning)
                    $warnOk = $true
                } catch {
                    try {
                        # All signature with hvServices
                        $sessionSvc.Session_SendMessage($hvServices, $sid, 'ERROR', $ServiceMessage_Warning)
                        $warnOk = $true
                    } catch {
                        Write-LogMessage -Message ('Warning failed for {0} : {1}' -f $target, $_.Exception.Message) -Level 'FAIL'
                        if ($PassThru) {
                            $results.Add([pscustomobject]@{
                                    SessionId = $sid
                                    UserName  = $ctx.User
                                    VDIName   = $ctx.VDI
                                    Action    = 'Warn'
                                    Status    = 'Failed'
                                    Error     = $_.Exception.Message
                                    Message   = $ServiceMessage_Warning
                                    Timestamp = Get-Date
                                }
                            )
                        }
                    }
                }

                if ($warnOk) {
                    Write-LogMessage -Message ('Sent warning to {0}' -f $target) -Level 'INFO'
                    if ($PassThru) {
                        $results.Add([pscustomobject]@{
                                SessionId = $sid
                                UserName  = $ctx.User
                                VDIName   = $ctx.VDI
                                Action    = 'Warn'
                                Status    = 'Success'
                                Message   = $ServiceMessage_Warning
                                Timestamp = Get-Date
                            }
                        )
                    }
                }
            }
        } else {
            Write-LogMessage -Message 'Send-Warning: No sessions selected after prompting.' -Level 'INFO'
        }

        # Wating period
        if ($WarnDelaySeconds -gt 0) { Start-Sleep -Seconds $WarnDelaySeconds }

        # 2 Phase: Logoff (batch; collect failure idx)
        $logoffFailedIdx = [System.Collections.Generic.List[int]]::new()
        $toLogoffIdx = [System.Collections.Generic.List[int]]::new()
        $toLogoff = [System.Collections.Generic.List[VMware.Hv.SessionId]]::new()

        for ($i = 0; $i -lt $validSessionIds.Count; $i++) {
            $sid = $validSessionIds[$i]
            $ctx = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }

            $target = _mkTarget -sid $sid -ctx $ctx
            if ($shouldPrompt) {
                if (-not $PSCmdlet.ShouldProcess($target, 'Logoff session')) {
                    Write-LogMessage -Message ('Logoff: Skipped by ShouldProcess -> {0}' -f $target) -Level 'INFO'
                    continue
                }
            }

            [void]$toLogoffIdx.Add($i)
            [void]$toLogoff.Add([VMware.Hv.SessionId]$sid)
        }

        if ($toLogoff.Count -gt 0) {
            $batchSucceeded = $false
            try {
                if ($UseForcedLogoff) {
                    $sessionSvc.Session_LogoffSessionsForced([VMware.Hv.SessionId[]]$toLogoff)
                } else {
                    $sessionSvc.Session_LogoffSessions([VMware.Hv.SessionId[]]$toLogoff)
                }
                $batchSucceeded = $true
                Write-LogMessage -Message ('Logoff submitted for {0} session(s) (Forced={1})' -f $toLogoff.Count, $UseForcedLogoff) -Level 'INFO'
            } catch {
                try {
                    if ($UseForcedLogoff) {
                        $sessionSvc.Session_LogoffSessionsForced($hvServices, [VMware.Hv.SessionId[]]$toLogoff)
                    } else {
                        $sessionSvc.Session_LogoffSessions($hvServices, [VMware.Hv.SessionId[]]$toLogoff)
                    }
                    $batchSucceeded = $true
                    Write-LogMessage -Message ('Logoff submitted (alt signature) for {0} session(s) (Forced={1})' -f $toLogoff.Count, $UseForcedLogoff) -Level 'INFO'
                } catch {
                    foreach ($i in $toLogoffIdx) {
                        $sid2 = $validSessionIds[$i]
                        $ctx2 = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }
                        [void]$logoffFailedIdx.Add($i)
                        Write-LogMessage -Message ('Logoff failed for {0} : {1}' -f (_mkTarget -sid $sid2 -ctx $ctx2), $_.Exception.Message) -Level 'FAIL'
                        if ($PassThru) {
                            $results.Add([pscustomobject]@{
                                    SessionId = $sid2
                                    UserName  = $ctx2.User
                                    VDIName   = $ctx2.VDI
                                    Action    = 'Logoff'
                                    Status    = 'Failed'
                                    Forced    = $UseForcedLogoff
                                    Error     = $_.Exception.Message
                                    Timestamp = Get-Date
                                }
                            )
                        }
                    }
                }
            }

            if ($batchSucceeded -and $PassThru) {
                foreach ($i in $toLogoffIdx) {
                    $sid2 = $validSessionIds[$i]
                    $ctx2 = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }
                    $results.Add([pscustomobject]@{
                            SessionId = $sid2
                            UserName  = $ctx2.User
                            VDIName   = $ctx2.VDI
                            Action    = 'Logoff'
                            Status    = 'Success'
                            Forced    = $UseForcedLogoff
                            Timestamp = Get-Date
                        }
                    )
                }
            }
        } else {
            Write-LogMessage -Message 'Logoff: No sessions selected after prompting.' -Level 'INFO'
        }

        # 3 Phase: Handle failures (try delete, per failed session)
        $deletedAny = $false
        if ($DeleteVDIOnFail -and $logoffFailedIdx.Count -gt 0) {
            Start-Sleep -Seconds $RetryDelaySeconds
            foreach ($idx in $logoffFailedIdx) {
                $sid = $validSessionIds[$idx]
                $ctx = if ($idx -lt $ctxList.Count) { $ctxList[$idx] } else { @{ User = $UserName; VDI = $VDIName } }

                # Resolve VDI and user context
                $vdn = if ($ctx.VDI) { $ctx.VDI } else { $VDIName }
                $usr = if ($ctx.User) { $ctx.User } else { $UserName }

                if ([string]::IsNullOrEmpty($vdn)) {
                    Write-LogMessage -Message ('Delete fallback: no VDI name available for SessionId={0}.' -f $sid) -Level 'WARNING'
                    if ($PassThru) {
                        $results.Add([pscustomobject]@{
                                SessionId = $sid
                                UserName  = $usr
                                VDIName   = $vdn
                                Action    = 'DeleteVDI'
                                Status    = 'Failed'
                                Error     = 'No VDI name available'
                                Timestamp = Get-Date
                            }
                        )
                    }
                    continue
                }

                if ($shouldPrompt) {
                    if (-not $PSCmdlet.ShouldProcess(('Session {0} (VDI={1})' -f $sid, $vdn), 'Delete VDI')) {
                        Write-LogMessage -Message ('Delete VDI: Skipped by ShouldProcess -> Session {0} (VDI={1})' -f $sid, $vdn) -Level 'INFO'
                        continue
                    }
                }

                try {
                    # Resolve machine
                    $machine = $null
                    try {
                        if (Get-Command -Name Find-HVMachine -ErrorAction SilentlyContinue) {
                            $machine = Find-HVMachine -HvServer $HvServer -DnsName $vdn -MaxCount 1
                            if ($machine) {
                                if (-not [string]::IsNullOrEmpty($usr)) {
                                    $machine = $machine | Where-Object { $_.Base.UserName -eq $usr } | Select-Object -First 1
                                } else {
                                    $machine = $machine | Select-Object -First 1
                                }
                            }
                        } else {
                            if (-not [string]::IsNullOrEmpty($usr)) {
                                $machine = Get-HVMachineSummary | Where-Object {
                                    $_.Base.DnsName -eq $vdn -and $_.Base.UserName -eq $usr
                                } | Select-Object -First 1
                            } else {
                                $machine = Get-HVMachineSummary | Where-Object {
                                    $_.Base.DnsName -eq $vdn
                                } | Select-Object -First 1
                            }
                        }
                    } catch {}

                    if ($machine -and $machine.Id) {
                        $deleteSpec = [VMware.Hv.MachineDeleteSpec]::new()
                        $deleteSpec.forceLogoffSession = $true
                        $deleteSpec.deleteFromDisk = [bool]$DeleteFromDisk

                        $hvServices.machine.Machine_Delete($machine.Id, $deleteSpec)
                        Write-LogMessage -Message ('Deleted VDI {0}{1} (DeleteFromDisk={2})' -f $vdn, (if ($usr) { ' for ' + $usr }else { '' }), $DeleteFromDisk) -Level 'INFO'
                        $deletedAny = $true

                        if ($PassThru) {
                            $results.Add([pscustomobject]@{
                                    SessionId      = $sid
                                    UserName       = $usr
                                    VDIName        = $vdn
                                    Action         = 'DeleteVDI'
                                    Status         = 'Success'
                                    DeleteFromDisk = $DeleteFromDisk
                                    Timestamp      = Get-Date
                                }
                            )
                        }
                    } else {
                        Write-LogMessage -Message ("Delete fallback: could not resolve machine for VDI '{0}'{1}." -f $vdn, (if ($usr) { ' and user ' + $usr }else { '' })) -Level 'WARNING'
                        if ($PassThru) {
                            $results.Add([pscustomobject]@{
                                    SessionId = $sid
                                    UserName  = $usr
                                    VDIName   = $vdn
                                    Action    = 'DeleteVDI'
                                    Status    = 'Failed'
                                    Error     = 'Machine not found'
                                    Timestamp = Get-Date
                                }
                            )
                        }
                    }
                } catch {
                    Write-LogMessage -Message ("Delete fallback failed for VDI '{0}' : {1}" -f $vdn, $_.Exception.Message) -Level 'FAIL'
                    if ($PassThru) {
                        $results.Add([pscustomobject]@{
                                SessionId = $sid
                                UserName  = $usr
                                VDIName   = $vdn
                                Action    = 'DeleteVDI'
                                Status    = 'Failed'
                                Error     = $_.Exception.Message
                                Timestamp = Get-Date
                            }
                        )
                    }
                }
            }
        }

        # 4 Phase: Restart (per failed session)
        $restartedAny = $false
        foreach ($idx in $logoffFailedIdx) {
            $sid = $validSessionIds[$idx]
            $ctx = if ($idx -lt $ctxList.Count) { $ctxList[$idx] } else { @{ User = $UserName; VDI = $VDIName } }

            if ($shouldPrompt) {
                if (-not $PSCmdlet.ShouldProcess(('Session {0}' -f $sid), 'Restart session')) {
                    Write-LogMessage -Message ('Restart: Skipped by ShouldProcess -> Session {0}' -f $sid) -Level 'INFO'
                    continue
                }
            }

            try {
                Start-Sleep -Seconds $RetryDelaySeconds
                $sessionSvc.Session_Restart($sid)
                $restartedAny = $true
                Write-LogMessage -Message ('Restarted session for SessionId={0}' -f $sid) -Level 'INFO'
                if ($PassThru) {
                    $results.Add([pscustomobject]@{
                            SessionId = $sid
                            UserName  = $ctx.User
                            VDIName   = $ctx.VDI
                            Action    = 'Restart'
                            Status    = 'Success'
                            Timestamp = Get-Date
                        }
                    )
                }
            } catch {
                Write-LogMessage -Message ('Failed to restart session for SessionId={0} : {1}' -f $sid, $_.Exception.Message) -Level 'FAIL'
                if ($PassThru) {
                    $results.Add([pscustomobject]@{
                            SessionId = $sid
                            UserName  = $ctx.User
                            VDIName   = $ctx.VDI
                            Action    = 'Restart'
                            Status    = 'Failed'
                            Error     = $_.Exception.Message
                            Timestamp = Get-Date
                        }
                    )
                }
            }
        }

        if ($PassThru) { return $results }
        return
    }
}
