function Send-HVWarningMessage {
    <#
.SYNOPSIS
    Sends a warning to Horizon session(s).
    No confirmation prompts unless -WhatIf or -Confirm is used.

.DESCRIPTION
    - Sends a message (ERROR severity by default).
    - Two parameter sets:
        - ByObject: -InputObject (pipeline), auto-extracts .Id and derives per-item User/VDI context
        - ById:     -SessionId / -SessionIds (with optional global UserName/VDIName)
    - With -PassThru, returns one detailed object per processed session.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.PARAMETER SessionId
    Single session id.

.PARAMETER SessionIds
    One or more session ids.

.PARAMETER UserName
    Username (for context/logging).

.PARAMETER VDIName
    VDI DNS/name (for context/logging and delete fallback).

.PARAMETER Message
    Message text to send. Default polite warning.

.PARAMETER Severity
    The severity level of the message. Valid values: INFO, WARNING, ERROR.

.PARAMETER PassThru
    If specified, returns detailed results per session processed
    PSCustomObject: with SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

.EXAMPLE
    # Sends a warning message to the specified session ID with the default WARNING severity.
    Send-HVWarningMessage -SessionId $sid -Message "Please log off soon"

.EXAMPLE
    Get-HVSessionList | Where-Object { $_.SessionData.IdleDuration -gt 120 } |
        Send-HVWarningMessage -Message "Idle timeout reached" -Severity ERROR -PassThru

.EXAMPLE
    # Sends an ERROR message to all sessions in $sessions and returns detailed output objects.
    $sessions | Send-HVWarningMessage -Message "Idle timeout reached" -Severity ERROR -PassThru

.OUTPUTS
    String (overall)
    PSCustomObject: When -PassThru is used, returns one or more detailed objects with
    SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

.NOTES
    Author:         Soeren Kahr
    Version:        2.1.2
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

        # Message options
        [Parameter(Mandatory = $false,
            HelpMessage = 'Message text to send. Default polite warning.')]
        [ValidateLength(0, 500)]
        [string]$Message,

        [Parameter(Mandatory = $false,
            HelpMessage = 'The severity level of the message. Valid values: INFO, WARNING, ERROR.')]
        [ValidateSet('INFO' , 'WARNING' , 'ERROR')]
        [string]$Severity = 'ERROR',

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
            Write-LogMessage -Message 'Send-HVWarningMessage: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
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
            Write-LogMessage -Message 'Send-HVWarningMessage: Session service is null.' -Level 'ERROR'
            if ($PassThru) {
                return [pscustomobject]@{
                    Status = 'Disconnected'
                    Error  = 'No session service'
                }
            }
            return
        }

        # Normalize/truncate message (PS 5.1 safe)
        $Message = $Message.Trim()
        if ([string]::IsNullOrEmpty($Message)) {
            $Message = 'Please save your work, you will be logged off shortly.'
        }

        # Truncate message if too long (Horizon API limitation)
        if ($Message.Length -gt 500) {
            $Message = $Message.Substring(0, 497) + '...'
            Write-LogMessage -Message 'Send-HVWarningMessage: Message truncated to 500 characters due to API limitations' -Level 'INFO'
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
            Write-LogMessage -Message 'Send-HVWarningMessage: No session IDs provided.' -Level 'WARNING'
            return
        }

        # Solid session service (.session vs .Session)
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
                Write-LogMessage -Message "Send-HVWarningMessage: Skipping invalid session ID: $($_.Exception.Message)" -Level 'FAIL'
            }
        }

        if ($validSessionIds.Count -eq 0) {
            Write-LogMessage -Message 'Send-HVWarningMessage: No valid session IDs after validation.' -Level 'WARNING'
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

        for ($i = 0; $i -lt $validSessionIds.Count; $i++) {
            $sid = $validSessionIds[$i]
            $ctx = if ($i -lt $ctxList.Count) { $ctxList[$i] } else { @{ User = $UserName; VDI = $VDIName } }

            $target = _mkTarget -sid $sid -ctx $ctx

            if ($shouldPrompt -and -not $PSCmdlet.ShouldProcess($target, "Send $Severity message")) {
                Write-LogMessage -Message "Skipped warning for $target" -Level 'INFO'
                continue
            }

            try {
                $sessionSvc.Session_SendMessage($sid, $Severity, $Message)
                Write-LogMessage -Message "Sent $Severity message to $target" -Level 'INFO'
                if ($PassThru) {
                    $results.Add([pscustomobject]@{
                            SessionId = $sid
                            UserName  = $ctx.User
                            VDIName   = $ctx.VDI
                            Action    = 'Warn'
                            Status    = 'Success'
                            Severity  = $Severity
                            Message   = $Message
                            Timestamp = Get-Date
                        }
                    )
                }
            } catch {
                Write-LogMessage -Message "Warning failed for $target : $($_.Exception.Message)" -Level 'FAIL'
                if ($PassThru) {
                    $results.Add([pscustomobject]@{
                            SessionId = $sid
                            UserName  = $ctx.User
                            VDIName   = $ctx.VDI
                            Action    = 'Warn'
                            Status    = 'Failed'
                            Severity  = $Severity
                            Message   = $Message
                            Error     = $_.Exception.Message
                            Timestamp = Get-Date
                        }
                    )
                }
            }
        }

        if ($PassThru) { return $results } else { return 'Warned' }
    }
}
