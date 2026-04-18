
class HorizonSession {

    [string]$User
    [string]$Pool
    [string]$Machine
    [datetime]$SessionStart
    [TimeSpan]$Uptime
    [int]$IdleDuration
    [string]$State
    [object]$SessionId
    [string]$Action

    [bool]$ForceLogoffAttempted = $false
    [bool]$ForceLogoffSucceeded = $false
    [string]$LastActionResult = ''
    [string]$ErrorMessage = ''

    HorizonSession([object]$sessionData) {
        $this.User = $sessionData.NamesData.UserName
        $this.Pool = $sessionData.NamesData.DesktopPoolCN
        $this.Machine = $sessionData.NamesData.MachineOrRDSServerDNS
        $this.IdleDuration = $sessionData.SessionData.IdleDuration
        $this.State = $sessionData.SessionData.SessionState
        $this.SessionId = $sessionData.Id
        $this.Action = 'Detected'

        if ($sessionData.SessionData.SessionDuration -is [TimeSpan]) {
            $this.Uptime = $sessionData.SessionData.SessionDuration
        } elseif ($sessionData.SessionData.SessionDuration) {
            $this.Uptime = [TimeSpan]::FromSeconds([double]$sessionData.SessionData.SessionDuration)
        } else {
            # Fallback - calculate from StartTime
            $this.Uptime = (New-TimeSpan -Start $sessionData.SessionData.StartTime)
        }
    }

    [bool] IsOverLimit([int]$limitMinutes) {
        return $this.IdleDuration -gt $limitMinutes
    }

    [bool] IsLoggedIn() {
        return $this.State -eq 'CONNECTED'
    }

    [void] ForceLogoff([object]$hvServices) {
        # Validate hvServices
        if (-not $hvServices) {
            $this.ErrorMessage = 'ForceLogoff: hvServices is null.'
            $this.Action = 'Failed'
            Write-LogMessage -Message $this.ErrorMessage -Level 'ERROR'
            return
        }

        # Validate SessionId
        if (-not $this.SessionId) {
            $this.ErrorMessage = 'ForceLogoff: SessionId missing.'
            $this.Action = 'Failed'
            Write-LogMessage -Message $this.ErrorMessage -Level 'ERROR'
            return
        }

        $this.ForceLogoffAttempted = $true

        try {
            # Call your existing function
            $result = ForceLogoff_User -SessionId $this.SessionId -UserName $this.User -VDIName $this.Machine

            if ($result -eq 'Forced Logged Off') {
                $this.ForceLogoffSucceeded = $true
                $this.Action = 'Warned and Logged Off'
                Write-LogMessage -Message "ForceLogoff succeeded for $($this.User) on $($this.Machine)" -Level 'INFO'
            } else {
                $this.ForceLogoffSucceeded = $false
                $this.Action = 'Failed'
                $this.ErrorMessage = "ForceLogoff: Unexpected result '$result' for $($this.User) on $($this.Machine)"
                Write-LogMessage -Message $this.ErrorMessage -Level 'ERROR'
            }
        } catch {
            $this.ForceLogoffSucceeded = $false
            $this.Action = 'Failed'
            $this.ErrorMessage = "ForceLogoff exception for $($this.User) on $($this.Machine): $($_.Exception.Message)"
            Write-LogMessage -Message $this.ErrorMessage -Level 'ERROR'
        }
    }

    [pscustomobject] ToReportObject() {
        return [pscustomobject]@{
            'Username'             = $this.User
            'VDI Name'             = $this.Machine
            'Connection Server'    = $this.ConnectionServer
            'Session Start'        = $this.SessionStart
            'Session Time (hrs)'   = [math]::Round($this.Uptime.TotalHours, 2)
            'Idle Duration (mins)' = $this.IdleMinutes
            'Action'               = $this.Action
            'Action Time'          = if ($this.ActionTime) { $this.ActionTime.ToString('MM/dd/yyyy HH:mm:ss') } else { '' }
        }
    }
}

function Get-LogFile {
    <#
.SYNOPSIS
    Helper function - Write-LogMessage

    Retrieves the global log file path.

.DESCRIPTION
    This function returns the path of the global log file where log messages are written.

.EXAMPLE
    Get-LogFile
    Retrieves the path of the global log file set by Enable-Log or Set-LogFile.

.NOTES
    Author:         Soeren Kahr
    Version:        1.0
    Created:        2025-08-12
    Last Modified:  2025-08-21
#>
    [CmdletBinding()]
    param()
    return $script:GlobalLogFile
}

function Get-ParameterValue {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Returns the first non-null, non-empty value for any of the given keys in a hashtable.

.DESCRIPTION
    Iterates the provided Keys (in order) and returns the first value found in Hash that is not:
        - $null
        - an empty/whitespace-only string
        - an empty collection (Count -eq 0)
    Hashtable key lookup in PowerShell is case-insensitive by default.

.PARAMETER Hash
    The hashtable (or IDictionary) to search.

.PARAMETER Keys
    Keys to test in order; the first usable value is returned.

.PARAMETER Default
    Optional default value to return when nothing matches (otherwise returns $null).

.OUTPUTS
    System.Object

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$Hash,

        [Parameter(Mandatory)]
        [string[]]$Keys,

        [Parameter()]
        [object]$Default = $null
    )

    foreach ($k in $Keys) {
        if ($Hash.Contains($k)) {
            $v = $Hash[$k]

            # Null
            if ($null -eq $v) { continue }

            # Empty string or whitespace
            if ($v -is [string]) {
                if ([string]::IsNullOrWhiteSpace($v)) { continue }
                return $v
            }

            # Empty collection
            if ($v -is [System.Collections.ICollection]) {
                if ($v.Count -eq 0) { continue }
                return $v
            }

            # Any other non-null value
            return $v
        }
    }

    return $Default
}

function New-HvEqualsFilter {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Creates a VMware.Hv.QueryFilterEquals for QueryService filtering.

.DESCRIPTION
    Validates inputs and returns a fully initialized QueryFilterEquals object.

.PARAMETER Member
    The entity member path to filter on (e.g., 'base.name', 'base.dnsName', 'base.desktop').

.PARAMETER Value
    The value to compare against.

.OUTPUTS
    VMware.Hv.QueryFilterEquals

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([VMware.Hv.QueryFilterEquals])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Member,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [object]$Value
    )

    try {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = $Member
        $f.value = $Value
        return $f
    } catch {
        Write-LogMessage -Message "New-HvEqualsFilter: failed to create filter for '$Member' : $($_.Exception.Message)" -Level 'FAIL'
    }
}

function New-HvLikeFilter {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Creates a VMware.Hv.QueryFilterLike with PowerShell wildcard conversion.

.DESCRIPTION
    Converts PowerShell '*' and '?' to SQL-like '%' and '_', and escapes existing '%' and '_'.

.PARAMETER Member
    The entity member path (e.g., 'base.name', 'base.dnsName').

.PARAMETER Pattern
    PowerShell-like pattern (supports '*' and '?').

.OUTPUTS
    VMware.Hv.QueryFilterLike

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([VMware.Hv.QueryFilterLike])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Member,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Pattern
    )

    # Escape existing SQL-like wildcards, then translate PS wildcards
    $p = $Pattern.Replace('%', '[%]').Replace('_', '[_]')
    $p = $p.Replace('*', '%').Replace('?', '_')

    try {
        $f = [VMware.Hv.QueryFilterLike]::new()
        $f.memberName = $Member
        $f.value = $p
        return $f
    } catch {
        Write-LogMessage -Message "New-HvLikeFilter: failed to create LIKE filter for '$Member' with pattern '$Pattern' : $($_.Exception.Message)" -Level 'FAIL'
    }
}

function Set-LogFile {
    <#
.SYNOPSIS
    Helper function - Write-LogMessage

    Sets the global log file path for logging messages.

.DESCRIPTION
    This function sets the global log file path where log messages will be written.

.PARAMETER Path
    The full path to the log file. If the directory does not exist, it will be created.

.PARAMETER PassThru
    If specified, the function returns the path of the log file after setting it.

.EXAMPLE
    Set-LogFile -Path "C:\Logs\app.log"

    Sets the global log file path to "C:\Logs\app.log". All subsequent log messages will be written to this file.

.NOTES
    Author:         Soeren Kahr
    Version:        1.1
    Created:        2025-08-04
    Last Modified:  2025-08-21
#>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory = $false)]
        [switch]$PassThru
    )

    try {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
    } catch {
        throw "Invalid path: '$Path' - $($_.Exception.Message)"
    }

    $dir = Split-Path -Path $fullPath -Parent

    try {
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -Path $dir -ItemType Directory -Force | Out-Null
        }
    } catch {
        throw "Failed to create directory '$dir' - $($_.Exception.Message)"
    }

    if ($PSCmdlet.ShouldProcess($fullPath, 'Set global log file')) {
        try {
            if (-not (Test-Path -LiteralPath $fullPath)) {
                New-Item -Path $fullPath -ItemType File -Force | Out-Null
            }
        } catch {
            throw "Failed to create log file '$fullPath' - $($_.Exception.Message)"
        }

        $script:GlobalLogFile = $fullPath
    }

    if ($PassThru) { return $script:GlobalLogFile }
}

function Disconnect_User {
    <#
.SYNOPSIS
    Disconnects a user session in VMware Horizon.

.DESCRIPTION
    This function disconnects a specified user session in VMware Horizon using the View API services.

.PARAMETER HvServer
    The Horizon server connection object. If not provided, the function will attempt to retrieve it.

.PARAMETER SessionId
    The ID of the user session to be logged off.
    This parameter is mandatory and must not be null or empty.

.PARAMETER UserName
    The username of the user to be logged off.
    This parameter is optional and can be used for logging purposes.

.PARAMETER VDIName
    The name of the VDI associated with the user session.
    This parameter is optional and can be used for logging purposes.

.OUTPUTS
    A string indicating the result of the operation:
    'Disconnected' if the session was disconnected successfully, or 'Failed to Disconnect' if there was an error.

.EXAMPLE
    # Disconnect a user session
    Disconnect_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Disconnect a user session using pipeline input
    $session | Disconnect_User -UserName $username -VDIName $vdiname

.NOTES
    Author:         Soeren Kahr
    Version:        1.2.1
    Created:        2025-09-25
    Last Modified:  2025-11-15
#>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = 'ID for the session')]
        [Alias('Id')]
        [ValidateNotNullOrEmpty()]
        [VMware.Hv.SessionId]$SessionId,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional username')]
        [ValidateLength(1, 63)]
        [string]$UserName,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional VDI name')]
        [ValidateLength(1, 255)]
        [string]$VDIName
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Disconnect_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'Disconnect_User: SessionId parameter is required.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_Disconnect($SessionId)
            Write-LogMessage -Message "Disconnect_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Disconnected'
            return $LastAction
            #return '{0}' -f 'Disconnected'
        } catch {
            Write-LogMessage -Message "Failed to Disconnect_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Disconnect'
            return $LastAction
            #return '{0}' -f 'Failed to Disconnect'
        }
    }
    end { }
}

function Enable-Log {
    <#
.SYNOPSIS
    Initializes classic text log + default JSONL object log. Removes old logs.

.DESCRIPTION
    Creates a 'Logs' folder in the same directory as the script.
    The log file is named after the script name + date + time.
    Deletes log files older than a configurable number of days.

.PARAMETER RetentionDays
    Days to keep logs (both .log and .jsonl). Default 45.
    Valid range is 1 to 1827 days (5 years). If set to 0, logs will not be deleted.

.PARAMETER LogRoot
    Root folder for logs. Default is the script's directory. If specified, this will override the script's directory.

.EXAMPLE
    # Initializes logging with a retention period of 14 days.
    Enable-Log -RetentionDays 14

.EXAMPLE
    # Initializes logging in the specified directory "C:\MyLogs" with a retention period of 30 days.
    Enable-Log -LogRoot "C:\MyLogs" -RetentionDays 30

.EXAMPLE
    # Initializes logging in the specified directory "C:\Logs".
    Enable-Log -LogRoot "C:\Logs"

.NOTES
    Author:         Soeren Kahr
    Version:        1.3
    Created:        2025-08-07
    Last Modified:  2025-08-21
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [ValidateRange(1, 1827)]
        [int]$RetentionDays = 45,

        [Parameter(Mandatory = $false)]
        [string]$LogRoot
    )

    # Find the script that called this function
    $callerScriptPath = (Get-PSCallStack | Where-Object {
            $_.Command -notlike '*Enable-Log*' -and $_.ScriptName
        } | Select-Object -First 1 -ExpandProperty ScriptName)

    # If we have a caller script, use its directory as base
    if ($callerScriptPath -and (Test-Path -LiteralPath $callerScriptPath)) {
        $baseDir = Split-Path -Path $callerScriptPath
        $scriptName = [IO.Path]::GetFileNameWithoutExtension($callerScriptPath)
    } else {
        $baseDir = $env:TEMP
        $scriptName = 'InteractiveSession'
    }

    # If LogRoot is specified, has 1. priority
    if ($LogRoot) { $baseDir = $LogRoot }

    $timestamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $logDir = Join-Path -Path $baseDir -ChildPath 'Logs'
    $objDir = Join-Path -Path $baseDir -ChildPath 'StructuredLogs'

    foreach ($d in @($logDir, $objDir)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -Path $d -ItemType Directory -Force | Out-Null
        }
    }

    $logFile = Join-Path -Path $logDir -ChildPath "$scriptName-$timestamp.log"
    $jsonlFile = Join-Path -Path $objDir -ChildPath "$scriptName-$timestamp.jsonl"

    # Set-LogFile function is in private folder
    Set-LogFile -Path $logFile
    $script:GlobalObjectLogFile = $jsonlFile

    Write-LogMessage -Message "Log file initialized: $logFile" -Level INFO
    Write-LogMessage -Message "Object log initialized: $jsonlFile" -Level INFO

    try {
        $cutoff = (Get-Date).AddDays(-$RetentionDays)

        Get-ChildItem -Path $logDir -Filter "$scriptName-*.log" -ErrorAction SilentlyContinue |
            Where-Object LastWriteTime -LT $cutoff |
            ForEach-Object {
                Remove-Item -Path $_.FullName -Force
                Write-LogMessage -Message "Removed old log file: $($_.FullName)" -Level INFO
            }

        Get-ChildItem -Path $objDir -Filter "$scriptName-*.jsonl" -ErrorAction SilentlyContinue |
            Where-Object LastWriteTime -LT $cutoff |
            ForEach-Object {
                Remove-Item -Path $_.FullName -Force
                Write-LogMessage -Message "Removed old object log: $($_.FullName)" -Level INFO
            }
    } catch {
        Write-LogMessage -Message "Failed to remove old logs: $($_.Exception.Message)" -Level FAIL
    }

    return $logFile
}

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

function ForceLogoff_User {
    <#
.SYNOPSIS
    Forces a user session to log off in VMware Horizon.

.DESCRIPTION
    This function forces a specified user session to log off in VMware Horizon using the View API services.

.PARAMETER HvServer
    The Horizon server connection object. If not provided, the function will attempt to retrieve it.

.PARAMETER SessionId
    The ID of the user session to be logged off.
    This parameter is mandatory and must not be null or empty.

.PARAMETER UserName
    The username of the user to be logged off.
    This parameter is optional and can be used for logging purposes.

.PARAMETER VDIName
    The name of the VDI associated with the user session.
    This parameter is optional and can be used for logging purposes.

.OUTPUTS
    A string indicating the result of the operation:
    'Forced Logged Off' if the session was logged off successfully, or 'Failed to Force Log Off' if there was an error.

.EXAMPLE
    # Force log off a user session
    ForceLogoff_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Force log off a user session using pipeline input
    $session | ForceLogoff_User -UserName $username -VDIName $vdiname

.NOTES
    Author:         Soeren Kahr
    Version:        1.1.1
    Created:        2025-09-25
    Last Modified:  2025-11-15
#>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = 'ID for the session')]
        [Alias('Id')]
        [ValidateNotNullOrEmpty()]
        [VMware.Hv.SessionId]$SessionId,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional username')]
        [ValidateLength(1, 63)]
        [string]$UserName,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional VDI name')]
        [ValidateLength(1, 255)]
        [string]$VDIName
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'ForceLogoff_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'ForceLogoff_User: SessionId is required and cannot be null or empty.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_LogoffForced($SessionId)
            Write-LogMessage -Message "ForceLogoff_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Forced Logged Off'
            return $LastAction

        } catch {
            Write-LogMessage -Message "Failed to ForceLogoff_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Force Log Off'
            return $LastAction

        }
    }
    end { }
}

function Get-HVExclusionList {
    <#
.SYNOPSIS
    Loads and normalizes excluded pools/users from a CSV.
.DESCRIPTION
    CSV must have headers: Pool, User (either/both may be present).
    Returns a hashtable with two HashSet[string] (case-insensitive).
#>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $result = @{
        Pools = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        Users = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    }

    if (-not (Test-Path $Path)) {
        Write-LogMessage -Message "Exclusion CSV not found: $Path" -Level 'WARNING'
        return $result
    }

    try {
        $csv = Import-Csv -Path $Path
    } catch {
        Write-LogMessage -Message "Failed to read exclusions CSV: $($_.Exception.Message)" -Level 'ERROR'
        return $result
    }

    foreach ($row in $csv) {
        if ($row.Pool) {
            $p = $row.Pool.Trim()
            if ($p) { [void]$result.Pools.Add($p.ToLower()) }
        }
        if ($row.User) {
            $u = $row.User.Trim()
            if ($u) { [void]$result.Users.Add($u.ToLower()) }
        }
    }

    Write-LogMessage -Message "Loaded exclusions. Pools: $($result.Pools.Count) | Users: $($result.Users.Count)" -Level 'INFO'
    return $result
}

function Get-HVGlobalSessionList {
    <#
.SYNOPSIS
    Retrieves all global Horizon View user sessions from every pod in a CPA environment.

.DESCRIPTION
    This function queries the Horizon GlobalSessionQueryService across all pods in a
    Cloud Pod Architecture (CPA) deployment to collect information about all active
    global sessions. It handles pagination automatically and safely, ensuring that
    null or empty results are processed without errors. Results from all pods are
    combined into a single .NET generic list for efficient processing.

    If no sessions are active, an empty list is returned instead of $null.

.PARAMETER HvServer
    The View API service object from Connect-HVServer.
    If not provided, the function attempts to use the global default.

.OUTPUTS
    System.Collections.Generic.List[object]
    Returns a combined list of session objects from all pods.

.EXAMPLE
    $globalSessions = Get-HVGlobalSessionList
    if ($globalSessions.Count -eq 0) { "No active global sessions." }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-06-11
    Last Modified:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVGlobalSessionList: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Aggregate list for all sessions across pods
    $sessionList = [System.Collections.Generic.List[object]]::new()

    # Get list of pods safely
    $pods = $null
    try {
        $pods = $hvServices.Pod.Pod_List()
    } catch {
        Write-LogMessage -Message "Failed to list pods: $($_.Exception.Message)" -Level 'ERROR'
        return $sessionList
    }
    if (-not $pods) {
        Write-Verbose 'No pods returned by Pod_List().'
        return $sessionList
    }

    foreach ($pod in $pods) {
        # Build a fresh query helper/spec per pod
        $queryServiceHelper = [VMware.Hv.GlobalSessionQueryServiceService]::new()
        $query = [VMware.Hv.GlobalSessionQueryServiceQuerySpec]::new()
        $query.pod = $pod.id

        $queryResults = $null
        $getNext = $false

        try {
            # Initial page
            $queryResults = $queryServiceHelper.GlobalSessionQueryService_QueryWithSpec($hvServices, $query)

            do {
                if ($getNext -and $queryResults -and $queryResults.id) {
                    $queryResults = $queryServiceHelper.GlobalSessionQueryService_GetNext($hvServices, $queryResults.id)
                }

                if ($queryResults -and $queryResults.results) {
                    # AddRange must receive a non-null collection
                    $sessionList.AddRange(@($queryResults.results))
                } else {
                    Write-Verbose "Pod [$($pod.id)]: page returned no results (null or empty)."
                }

                $getNext = $true

                # remainingCount can be null; guard it
                $remaining = 0
                if ($queryResults -and $null -ne $queryResults.remainingCount) {
                    $remaining = [int]$queryResults.remainingCount
                }
            } while ($queryResults -and $remaining -gt 0)

        } catch {
            Write-LogMessage -Message "GlobalSession query failed for pod [$($pod.id)]: $($_.Exception.Message)" -Level 'ERROR'
        } finally {
            # Always attempt to delete the query session to avoid leaks
            try {
                if ($queryResults -and $queryResults.id) {
                    $queryServiceHelper.GlobalSessionQueryService_Delete($hvServices, $queryResults.id)
                }
            } catch {
                Write-Verbose "GlobalSessionQueryService_Delete failed for pod [$($pod.id)]: $($_.Exception.Message)"
            }
        }
    }

    return $sessionList
}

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

function Get-HVMachineDetail {
    <#
.SYNOPSIS
    Get detailed information about virtual machines in a VMware Horizon environment.

.DESCRIPTION
    The Get-HVMachineDetail cmdlet retrieves detailed information about VDIs in VMware Horizon environment.
    It provides insights into machine names, user, pool, state, host, datastore, and creation times.
    This cmdlet is useful for administrators who need to monitor and manage VDIs within VMware Horizon infrastructure.

.PARAMETER HvServer
    View API service object from Connect-HVServer. If omitted, the global default is used.

.PARAMETER SortBy
    The property by which to sort the results. Default is 'data.name'.

.PARAMETER Descending
    Switch to sort the results in descending order. Default is ascending order.

.EXAMPLE
    # Retrieves detailed information about VDIs from the Horizon server, sorted by machine name in descending order.
    Get-HVMachineDetail

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.NOTES
    Author:         Soeren Kahr
    Version:        1.1
    Created:        2025-09-21
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [string]$SortBy = 'data.name',
        [switch]$Descending
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVMachineDetail: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    $queryService = [VMware.Hv.QueryServiceService]::new()
    $defn = [VMware.Hv.QueryDefinition]::new()
    $defn.queryEntityType = 'MachineDetailsView'
    $defn.sortBy = $SortBy
    $defn.sortDescending = [bool]$Descending

    $queryResults = $null
    try {
        $queryResults = $queryService.QueryService_Create($hvServices, $defn)

        while ($null -ne $queryResults.results) {
            foreach ($result in $queryResults.Results) {
                $vm = [VMware.Hv.MachineDetailsView]$result

                # No null values for these properties
                $name = $vm.Data.Name
                $userstatus = $vm.Data.BasicState
                $machineid = $vm.Id

                if ($vm.SessionData) {
                    $onlinedUser = $vm.SessionData.UserName
                } else {
                    $onlinedUser = $null
                }

                if ($vm.DesktopData) {
                    $poolName = $vm.DesktopData.Name
                } else {
                    $poolName = $null
                }

                if ($vm.ManagedMachineDetailsData) {
                    $hostName = $vm.ManagedMachineDetailsData.HostName
                    $dataStore = $vm.ManagedMachineDetailsData.DatastorePaths
                    $createTime = $vm.ManagedMachineDetailsData.CreateTime
                } else {
                    $hostName = $null
                    $dataStore = $null
                    $createTime = $null
                }

                [pscustomobject]@{
                    MachineName = $name
                    MachineId   = $machineid
                    User        = $onlinedUser
                    Pool        = $poolName
                    State       = $userstatus
                    Host        = $hostName
                    Datastore   = $dataStore
                    Created     = $createTime
                }
            }

            if ($null -eq $queryResults.id) { break }
            $queryResults = $queryService.QueryService_GetNext($hvServices, $queryResults.id)
        }
    } finally {
        if ($null -ne $queryResults -and $null -ne $queryResults.id) {
            $queryService.QueryService_Delete($hvServices, $queryResults.id)
        }
    }
}

function Get-HVMachineList {
    <#
.SYNOPSIS
    Retrieves all Horizon machines (desktops / RDS hosts).

.DESCRIPTION
    Queries Horizon View API for MachineSummaryView via QueryService.
    Returns a .NET List[object]. If no machines are found, an empty list is returned.
    Always deletes the query to avoid leaks.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[object]

.EXAMPLE
    $machines = Get-HVMachineList
    if ($machines.Count -eq 0) { "No machines found" }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-12
    Last Modified:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVMachineList: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Define the query to retrieve all machine summaries
    $qSvc = [VMware.Hv.QueryServiceService]::new()
    $qDef = [VMware.Hv.QueryDefinition]::new()
    $qDef.queryEntityType = 'MachineSummaryView'

    # Prepare an empty generic list to hold machine results
    $machines = [System.Collections.Generic.List[object]]::new()
    $qr = $null
    $getNext = $false

    try {
        # Create initial query
        $qr = $qSvc.QueryService_Create($hvServices, $qDef)

        # Loop through paged results
        do {
            if ($getNext -and $qr -and $qr.id) {
                $qr = $qSvc.QueryService_GetNext($hvServices, $qr.id)
            }

            # Only add results if not null
            if ($qr -and $qr.results) {

                # AddRange requires a non-null collection
                $machines.AddRange(@($qr.results))
            }

            $getNext = $true

            # Get remaining count safely
            $remaining = if ($qr -and $qr.remainingCount) { [int]$qr.remainingCount } else { 0 }
        } while ($qr -and $remaining -gt 0)

    } catch {
        Write-LogMessage -Message "Get-HVMachineList: Query failed: $($_.Exception.Message)" -Level 'FAIL'
    } finally {
        # Always try to delete the query session to prevent memory/resource leaks
        try {
            if ($qr -and $qr.id) { $qSvc.QueryService_Delete($hvServices, $qr.id) }
        } catch {}
    }

    return $machines
}

function Get-HVMachineSummary {
    <#
.SYNOPSIS
    Query Horizon machines by pool, name, DNS, or state and return concise summaries.

.DESCRIPTION
    Wraps Find-HVMachine (MachineNamesView) with simple guardrails:
        - Requires at least one filter (PoolName/MachineName/DnsName/State) to avoid "return everything".
        - Uses named parameters to call Find-HVMachine.
        - Emits verbose diagnostics (no Write-Host).
        - Optionally writes the result to JSON.
    Returns an array (may be empty). Never $null.

.PARAMETER HvServer
    Horizon API connection from Connect-HVServer. Optional.

.PARAMETER PoolName
    Desktop pool system name to filter on.

.PARAMETER MachineName
    Machine display name to filter on. Wildcards supported by Find-HVMachine.

.PARAMETER DnsName
    DNS/FQDN to filter on. Wildcards supported by Find-HVMachine.

.PARAMETER State
    Basic state to filter on (e.g. AVAILABLE, CONNECTED, ERROR, ...).

.PARAMETER SuppressInfo
    If set, suppress warning when no machines are found.

.PARAMETER JsonFilePath
    Optional path to write the result as UTF-8 JSON.

.EXAMPLE
    Get-HVMachineSummary -PoolName 'WIN10POOL' -State CONNECTED -Verbose

.EXAMPLE
    Get-HVMachineSummary -DnsName 'w10-*' -JsonFilePath 'out\machines.json'

.OUTPUTS
    object[]   (MachineNamesView[])

.NOTES
    Author:         Soeren Kahr
    Version:        2.1
    Created:        2025-08-22
    Last Modified:  2025-09-18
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
        [ValidateSet('PROVISIONING', 'PROVISIONING_ERROR', 'WAIT_FOR_AGENT', 'CUSTOMIZING',
            'DELETING', 'MAINTENANCE', 'ERROR', 'PROVISIONED', 'AGENT_UNREACHABLE', 'UNASSIGNED_USER_CONNECTED',
            'CONNECTED', 'UNASSIGNED_USER_DISCONNECTED', 'DISCONNECTED', 'AGENT_ERR_STARTUP_IN_PROGRESS',
            'AGENT_ERR_DISABLED', 'AGENT_ERR_INVALID_IP', 'AGENT_ERR_NEED_REBOOT', 'AGENT_ERR_PROTOCOL_FAILURE',
            'AGENT_ERR_DOMAIN_FAILURE', 'AGENT_CONFIG_ERROR', 'ALREADY_USED', 'AVAILABLE', 'IN_PROGRESS', 'DISABLED',
            'DISABLE_IN_PROGRESS', 'VALIDATING', 'UNKNOWN')]
        [string]$State,

        [Parameter()]
        [string]$JsonFilePath,

        [Parameter()]
        [bool]$SuppressInfo = $true
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVMachineSummary: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Guard: avoid accidental full-scan without filters
    $hasFilter = $PSBoundParameters.ContainsKey('PoolName') -or
    $PSBoundParameters.ContainsKey('MachineName') -or
    $PSBoundParameters.ContainsKey('DnsName') -or
    $PSBoundParameters.ContainsKey('State')

    if (-not $hasFilter) {
        if (-not $SuppressInfo) {
            Write-LogMessage -Message 'No filters provided. Specify at least one of -PoolName, -MachineName, -DnsName, or -State.' -Level 'WARNING'
        }
        return @()
    }

    Write-Verbose ('Querying with filters: {0}' -f (
            (@('PoolName', 'MachineName', 'DnsName', 'State') |
                Where-Object { $PSBoundParameters.ContainsKey($_) } |
                ForEach-Object { "$_=$($PSBoundParameters[$_])" }) -join '; '
        ))

    # Call the lightweight finder using named parameters
    $list = @()
    try {
        $list = Find-HVMachine -HvServer $HvServer `
            -PoolName $PoolName -MachineName $MachineName `
            -DnsName $DnsName -State $State
    } catch {
        Write-LogMessage -Message "Get-HVMachineSummary: Find-HVMachine failed: $($_.Exception.Message)" -Level 'FAIL'
        return @()
    }

    # Normalize output to array & optionally warn
    if (-not $list -or $list.Count -eq 0) {
        if (-not $SuppressInfo) {
            Write-Verbose 'Get-HVMachineSummary: No machines matched.'
            Write-LogMessage -Message 'No machine(s) found.' -Level 'WARNING'
        }
        $list = @()
    }

    # Optional JSON export
    if ($PSBoundParameters.ContainsKey('JsonFilePath') -and $JsonFilePath) {
        try {
            $dir = Split-Path -Path $JsonFilePath -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
            $list | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $JsonFilePath -Encoding utf8
            Write-Verbose ('Wrote JSON: {0}' -f $JsonFilePath)
        } catch {
            Write-Warning ("Failed to write JSON file '{0}': {1}" -f $JsonFilePath, $_.Exception.Message)
        }
    }

    return @($list)
}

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

function Get-HVSessionList {
    <#
.SYNOPSIS
    Retrieves all active Horizon View user sessions.

.DESCRIPTION
    Queries Horizon View API for SessionLocalSummaryView via QueryService.
    Returns a .NET List[object]. If no sessions are found, an empty list is returned.
    Always deletes the query to avoid leaks.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[object]

.EXAMPLE
    $sessions = Get-HVSessionList
    if ($sessions.Count -eq 0) { "No sessions found" }

.NOTES
    Author:         Soeren Kahr
    Version:        1.4
    Created:        2025-08-12
    Last Modified:  2025-09-01
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[object]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVSessionList: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Define the query to retrieve all session summaries
    $qSvc = [VMware.Hv.QueryServiceService]::new()
    $qDef = [VMware.Hv.QueryDefinition]::new()
    $qDef.queryEntityType = 'SessionLocalSummaryView'

    # Prepare an empty generic list to hold session results
    $sessions = [System.Collections.Generic.List[object]]::new()
    $qr = $null
    $getNext = $false

    try {
        # Create initial query
        $qr = $qSvc.QueryService_Create($hvServices, $qDef)

        # Loop through paged results
        do {
            if ($getNext -and $qr -and $qr.id) {
                $qr = $qSvc.QueryService_GetNext($hvServices, $qr.id)
            }

            # Only add results if not null
            if ($qr -and $qr.results) {

                # AddRange requires a non-null collection
                $sessions.AddRange(@($qr.results))
            }

            $getNext = $true

            # Get remaining count safely
            $remaining = if ($qr -and $qr.remainingCount) { [int]$qr.remainingCount } else { 0 }
        } while ($qr -and $remaining -gt 0)

    } catch {
        Write-LogMessage -Message "Get-HVSessionList: Query failed: $($_.Exception.Message)" -Level 'FAIL'
    } finally {
        # Always try to delete the query session to prevent memory/resource leaks
        try {
            if ($qr -and $qr.id) { $qSvc.QueryService_Delete($hvServices, $qr.id) }
        } catch {}
    }

    return $sessions
}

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

function Get-StoredCredential {
    <#
.SYNOPSIS
    Retrieves or creates stored credentials securely using .clixml files.

.DESCRIPTION
    This function manages credentials used for authentication with systems such as ESXi, vCenter, HCX, or Horizon.
    If a credential file exists in the specified directory, it is imported.
    If not-or if importing fails-the function prompts the user for credentials
    and stores them securely in a .clixml file for future use.
    This ensures consistent and secure automation without storing plain-text passwords.

    Optionally, the -ForceNew switch allows users to prompt for fresh credentials and overwrite the existing file.

.PARAMETER CredentialDirectory
    The full path to the directory where the credential file is stored or should be created.

.PARAMETER CredentialName
    The name of the credential file (without the .clixml extension). Default is 'ConnectCreds'.

.PARAMETER ForceNew
    Forces a new credential prompt and overwrites the existing file if it exists.

.EXAMPLE
    # Loads the credentials from C:\Scripts\Creds\vCenter.clixml or prompts to create them if not present.
    Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -CredentialName "vCenter"

.EXAMPLE
    # Prompts for new credentials and overwrites the existing ConnectCreds.clixml file.
    Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -ForceNew

.NOTES
    Author:         Soeren Kahr
    Version:        1.6
    Created:        2024-11-06
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true,
            HelpMessage = 'Directory path to store or retrieve the credential file')]
        [ValidateNotNullOrEmpty()]
        [string]$CredentialDirectory,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Name of the credential file (without extension)')]
        [ValidateNotNullOrEmpty()]
        [string]$CredentialName = 'ConnectCreds',

        [Parameter(Mandatory = $false,
            HelpMessage = 'Force prompt for new credentials and overwrite existing file')]
        [switch]$ForceNew
    )

    $CredentialFilePath = Join-Path -Path $CredentialDirectory -ChildPath "$CredentialName.clixml"

    if ($ForceNew -or -not (Test-Path -Path $CredentialFilePath)) {
        if (-not (Test-Path -Path $CredentialDirectory)) {
            [void](New-Item -ItemType Directory -Path $CredentialDirectory -Force)
            Write-LogMessage -Message "Forced to create credential directory: $CredentialDirectory" -Level 'INFO'
        }
        $creds = Get-Credential
        try {
            $creds | Export-Clixml -Path $CredentialFilePath
            Write-LogMessage -Message "Credential $CredentialName stored successfully." -Level 'INFO'
        } catch {
            Write-LogMessage -Message "Failed to save credentials to: $CredentialFilePath : $($_.Exception.Message)" -Level 'FAIL'
        }
    } else {
        try {
            $creds = Import-Clixml -Path $CredentialFilePath
            if (-not ($creds -is [System.Management.Automation.PSCredential])) {
                throw 'Invalid credential object'
            }
            Write-LogMessage -Message "Retrieved credential for user: $($creds.UserName) from $CredentialFilePath" -Level 'INFO'
        } catch {
            Write-LogMessage -Message 'Failed to import valid credentials. Prompting for new credentials...' -Level 'WARNING'
            $creds = Get-Credential
            try {
                $creds | Export-Clixml -Path $CredentialFilePath
                Write-LogMessage -Message "Credential $CredentialName stored successfully after recovery." -Level 'INFO'
            } catch {
                Write-LogMessage -Message "Failed to save new credentials to: $CredentialFilePath : $($_.Exception.Message)" -Level 'FAIL'
            }
        }
    }

    return $creds
}

function Get-ViewAPIService {
    <#
.SYNOPSIS
    Retrieves the View API service (ExtensionData) from the Horizon server connection.

.DESCRIPTION
    Returns the ExtensionData of a connected Horizon View server
    either passed as a parameter or from the default global connection.

.PARAMETER HvServer
    Optional. A ViewServerImpl object representing a connected Horizon server.

.OUTPUTS
    ViewAPI ExtensionData object, or $null if not connected or invalid.

.NOTES
    Get-ViewAPIService function is orginally part of VMware.Hv.Helper module.

    This version has been modified to fit into the Power.UTB module.

    Aurhor:         Soeren Kahr
    Version:        1.4 (modified version from VMware.Hv.Helper)
    Created:        2025-06-08
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [object]$HvServer
    )

    # If server is passed as parameter
    if ($HvServer) {
        if ($HvServer.GetType().Name -ne 'ViewServerImpl') {
            Write-LogMessage -Message "Expected HvServer type is 'ViewServerImpl', but received: [$($HvServer.GetType().Name)]" -Level 'ERROR'
            return $null
        }

        if (-not $HvServer.IsConnected) {
            Write-LogMessage -Message 'HvServer is not connected.' -Level 'ERROR'
            return $null
        }

        return $HvServer.ExtensionData
    }

    # Fallback to default global HV server
    if ($global:DefaultHVServers -and $global:DefaultHVServers.Count -gt 0) {
        $default = $global:DefaultHVServers[0]

        if ($default.IsConnected) {
            return $default.ExtensionData
        } else {
            Write-LogMessage -Message 'Default Horizon server is not connected.' -Level 'ERROR'
            return $null
        }
    }

    Write-LogMessage -Message 'No Horizon server connection available.' -Level 'ERROR'
    return $null
}

function Get-VMInformation {
    <#
.SYNOPSIS
    Get detailed information from one or more VM objects.

.DESCRIPTION
    Retrieves VM metadata including host, cluster, vCenter, datastores, network, IP, and VMware Tools state.
    Supports both pipeline input and -Name parameter.

.PARAMETER Name
    Name(s) of VM(s) to retrieve information for (non-pipeline).

.PARAMETER InputObject
    One or more VM objects piped into the function.

.EXAMPLE
    Get-VM -Name VM1, VM2 | Get-VMInformation

.EXAMPLE
    Get-VMInformation -Name VM1, VM2

.NOTES
    This function is forked and adapted from the original Get-VMInfo function by Luc Dekens

    This version has been modified to fit into the Power.UTB module.

    Author:         Soeren Kahr
    Version:        1.7 (adapted from original by Luc Dekens)
    Created:        2024-11-09
    Last Modified:  2025-10-05
#>
    [CmdletBinding(DefaultParameterSetName = 'Pipeline')]
    param (
        [Parameter(ParameterSetName = 'NonPipeline', Position = 0)]
        [string[]]$Name,

        [Parameter(ParameterSetName = 'Pipeline', ValueFromPipeline = $true)]
        [PSObject[]]$InputObject
    )

    begin {
        if (-not $Global:DefaultVIServer) {
            throw 'You must be connected to a vCenter Server.'
        }
        $results = @()
        $i = 1
    }

    process {
        if ($PSCmdlet.ParameterSetName -eq 'NonPipeline') {
            $InputObject = Get-VM -Name $Name -ErrorAction Stop
        }

        foreach ($vm in $InputObject) {
            if ($null -eq $vm -or -not $vm.VMHost) {
                Write-LogMessage -Message "Invalid VM object: $($vm.Name)" -Level 'WARNING'
                continue
            }

            try {
                $vCenter = ($vm.Uid -split '@')[-1] -split ':' | Select-Object -First 1
                $results += [PSCustomObject]@{
                    Name        = $vm.Name
                    PowerState  = $vm.PowerState
                    vCenter     = $vCenter
                    Datacenter  = ($vm.VMHost | Get-Datacenter).Name
                    Cluster     = ($vm.VMHost | Get-Cluster).Name
                    VMHost      = $vm.VMHost
                    Datastore   = ($vm | Get-Datastore).Name -join ', '
                    FolderName  = $vm.Folder
                    GuestOS     = $vm.ExtensionData.Config.GuestFullName
                    NetworkName = ($vm | Get-NetworkAdapter).NetworkName -join ', '
                    IPAddress   = ($vm.ExtensionData.Summary.Guest.IPAddress) -join ', '
                    MacAddress  = ($vm | Get-NetworkAdapter).MacAddress -join ', '
                    VMTools     = $vm.ExtensionData.Guest.ToolsVersionStatus2
                }
            } catch {
                Write-LogMessage -Message "Error processing VM $($vm.Name) : $($_.Exception.Message)" -Level 'FAIL'
            } finally {
                Write-Progress -Activity 'Processing VMs' -Status "$i completed" -PercentComplete (($i / $InputObject.Count) * 100)
                $i++
            }
        }
    }

    end {
        $results
    }
}

function Get-VMToolsRunningStatus {
    <#
.SYNOPSIS
    Checks if VMware Tools are continuously running for a minimum time on a VM.

.DESCRIPTION
    Waits until VMware Tools status is 'guestToolsRunning' continuously for at least 5 minutes.
    Times out after a configurable timeout (default 10 minutes).

.PARAMETER vmView
    The virtual machine view object to check.

.PARAMETER TimeoutMinutes
    How long to wait in total before giving up. Default: 10 minutes.

.PARAMETER StableMinutes
    How long VMware Tools must run continuously before success. Default: 5 minutes.

.EXAMPLE
    Get-VMToolsRunningStatus -vmView $vmView

.NOTES
    Author:         Soeren Kahr
    Version:        1.5
    Created:        2024-06-30
    Last Modified:  2025-07-31
#>
    [CmdletBinding()]
    [OutputType([Boolean])]
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        [Vmware.Vim.VirtualMachine]$vmView,

        [int]$TimeoutMinutes = 10,
        [int]$StableMinutes = 5
    )

    Write-Verbose "Checking VMware Tools status on '$($vmView.Name)'"
    $timeout = [DateTime]::Now.AddMinutes($TimeoutMinutes)
    $toolsRunning = $false
    $startRunningTime = $null

    while ([DateTime]::Now -lt $timeout) {
        $vmView.UpdateViewData('Guest.ToolsRunningStatus')
        $VMToolStatus = $vmView.Guest.ToolsRunningStatus

        if ($VMToolStatus -eq 'guestToolsRunning') {
            if (-not $startRunningTime) {
                $startRunningTime = [DateTime]::Now
                Write-Verbose "VMware Tools is now running on '$($vmView.Name)'"
            }

            if ([DateTime]::Now -ge $startRunningTime.AddMinutes($StableMinutes)) {
                $toolsRunning = $true
                break
            }
        } else {
            if ($startRunningTime) {
                Write-Verbose "VMware Tools stopped on '$($vmView.Name)', resetting timer"
            } else {
                Write-Verbose "Waiting for VMware Tools to start on '$($vmView.Name)'"
            }
            $startRunningTime = $null
        }

        Start-Sleep -Seconds 10
    }

    if ($toolsRunning) {
        Write-Verbose "VMware Tools ran continuously for $StableMinutes minutes on '$($vmView.Name)'"
        return $true
    } else {
        Write-Verbose "Timeout: VMware Tools did not run continuously for $StableMinutes minutes"
        return $false
    }
}

function GetCSInfo {
    <#
.SYNOPSIS
    Retrieves information about all Horizon View Connection Servers.

.DESCRIPTION
    Queries Horizon View API for ConnectionServerHealth via ConnectionServerHealth service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # # Call the function and store the result
    $csinfo = GetCSInfo

.EXAMPLE
    # Filters the connection servers by name.
    $csinfo | Where-Object { $_.'Connection Server' -eq 'cs1.domain.local' }

.EXAMPLE
    # Filters the connection servers by status.
    $csinfo | Where-Object { $_.Status -ne 'OK' }

.EXAMPLE
    # Filters the connection servers by version.
    $csinfo | Where-Object { $_.Version -lt '8' }

.EXAMPLE
    # Filters the connection servers by certificate health.
    $csinfo | Where-Object { -not $_.'Certificate Health' }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetCSInfo: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold connection server info
    $csinfo = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        $cs = $hvservices.ConnectionServerHealth.ConnectionServerHealth_List()
    } catch {
        return
    }

    if (-not $cs -or $cs.Count -eq 0) {
        Write-LogMessage -Message 'GetCSInfo: No Connection Servers found' -Level 'INFO'
        return
    }

    # Create custom objects for each connection server
    foreach ($c in $cs) {
        $csinfo.Add([PSCustomObject]@{
                'Connection Server'  = $c.Name
                'Status'             = $c.Status
                'Version'            = $c.Version
                'Certificate Health' = $c.CertificateHealth.Valid
            }
        )
    }

    # Return object for further processing
    return $csinfo
}

function GetDtPools {
    <#
.SYNOPSIS
    Retrieves information about all Horizon View Desktop Pools.

.DESCRIPTION
    Queries Horizon View API for DesktopSummaryView via QueryService service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # Call the function and store the result
    $dtpools = GetDtPools

.EXAMPLE
    # Filters the pools by name.
    $dtpools | Where-Object { $_.'Pool Name' -eq 'TestPool1' }

.EXAMPLE
    # Filters the pools by enabled status.
    $dtpools | Where-Object { $_.Enabled -eq $true }

.EXAMPLE
    # Filters the pools by number of sessions.
    $dtpools | Where-Object { $_.Sessions -gt 0 }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetDtPools: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold info
    $dtpools = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        # Run PowerCLI Statements
        $qDef = [VMware.Hv.QueryDefinition]::new()
        $qDef.queryEntityType = 'DesktopSummaryView'

        $qSvc = [VMware.Hv.QueryServiceService]::new()
        $sresult = $qSvc.QueryService_Query($hvServices, $qDef)
        $qSvc.QueryService_Deleteall($hvServices)
    } catch {
        Write-LogMessage -Message "GetDtPools: An error occurred when getting desktop pools $($_.Exception.Message)" -Level 'FAIL'
        return
    }

    if (-not $sresult -or $sresult.results.Count -eq 0) {
        Write-LogMessage -Message 'GetDtPools: No desktop pools found' -Level 'INFO'
        return
    }

    Write-LogMessage -Message "GetDtPools: There are $($sresult.results.Count) pools" -Level 'INFO'

    # Map poolname to ID
    $script:dtpool = @{}
    foreach ($item in $sresult.Results) {
        $script:dtpool[$item.DesktopSummaryData.Name] = $item.id
    }

    # Create custom objects for each pool
    foreach ($item in $sresult.Results) {
        $dtpools.Add([PSCustomObject]@{
                'Pool Name'       = $item.DesktopSummaryData.Name
                'Enabled'         = $item.DesktopSummaryData.Enabled
                'Type'            = $item.DesktopSummaryData.Type
                'Source'          = $item.DesktopSummaryData.Source
                'User Assignment' = $item.DesktopSummaryData.UserAssignment
                'Machines'        = $item.DesktopSummaryData.NumMachines
                'Sessions'        = $item.DesktopSummaryData.NumSessions
                'Deleting'        = $item.DesktopSummaryData.Deleting
            }
        )
    }

    # Return object for further processing
    return $dtpools
}

function GetMachines {
    <#
.SYNOPSIS
    Retrieves information about all machines in the VMware Horizon environment.

.DESCRIPTION
    Queries Horizon View API for MachineNamesView via QueryService service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # Call the function and store the result
    $machines = GetMachines

.EXAMPLE
    # Filters the machines by username.
    $machines | Where-Object { $_.Machine -like '*user3*' }

.EXAMPLE
    # Filters the machines by pool.
    $machines | Where-Object { $_.Pool -eq 'dt-pool-persistent' }

.EXAMPLE
    # Filters the machines by OS.
    $machines | Where-Object { $_.OS -like '*Windows 10*' }

.EXAMPLE
    # Filters the machines by status.
    $machines | Where-Object { $_.Status -eq 'CONNECTED' }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetMachines: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold info
    $machines = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        # Run PowerCLI Statements
        $qDef = [VMware.Hv.QueryDefinition]::new()
        $qDef.queryEntityType = 'MachineNamesView'

        $qSvc = [VMware.Hv.QueryServiceService]::new()
        $sresult = $qSvc.QueryService_Query($hvServices, $qDef)
        $qSvc.QueryService_Deleteall($hvServices)
    } catch {
        Write-LogMessage -Message "GetMachines: An error occurred when getting machines $($_.Exception.Message)" -Level 'FAIL'
        return
    }

    if (-not $sresult -or $sresult.results.Count -eq 0) {
        Write-LogMessage -Message 'GetMachines: No machines found' -Level 'INFO'
        return
    }

    Write-LogMessage -Message "GetMachines: There are $($sresult.results.Count) machines" -Level 'INFO'

    # Map desktop name to ID
    $script:dtlookup = @{}
    foreach ($item in $sresult.Results) {
        $script:dtlookup[$item.Base.Name] = $item.id
    }

    # Create custom objects for each machine
    foreach ($item in $sresult.Results) {
        $machines.Add([PSCustomObject]@{
                'Machine'       = $item.Base.Name
                'Pool'          = $item.Base.DesktopName
                'OS'            = $item.Base.OperatingSystem
                'Architecture'  = $item.Base.OperatingSystemArchitecture
                'Agent Version' = $item.Base.AgentVersion
                'Status'        = $item.Base.BasicState
            }
        )
    }

    # Return object for further processing
    return $machines
}

function GetSessions {
    <#
.SYNOPSIS
    Retrieves session information from a VMware Horizon environment.

.DESCRIPTION
    Queries Horizon View API for SessionLocalSummaryView via QueryService service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # Call the function and store the result
    $sessions = GetSessions

.EXAMPLE
    # Example: Filter sessions by idle duration greater than 50 minutes
    $sessions | Where-Object { $_.'Idle Duration' -gt 50 }

.EXAMPLE
    # Example: Filter sessions by username
    $sessions | Where-Object { $_.'Username' -eq 'home.lab\user3' }

.EXAMPLE
    # Example: Filter sessions by state
    $sessions | Where-Object { $_.'Session State' -eq 'CONNECTED' }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetSessions: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold info
    $sessions = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        # Run PowerCLI Statements
        $qDef = [VMware.Hv.QueryDefinition]::new()
        $qDef.queryEntityType = 'SessionLocalSummaryView'

        $qSvc = [VMware.Hv.QueryServiceService]::new()
        $sresult = $qSvc.QueryService_Query($hvServices, $qDef)
        $qSvc.QueryService_Deleteall($hvServices)
    } catch {
        Write-LogMessage -Message "GetSessions: An error occurred when getting sessions $($_.Exception.Message)" -Level 'FAIL'
        return
    }

    if (-not $sresult -or $sresult.results.count -eq 0) {
        Write-LogMessage -Message 'GetSessions: No sessions found' -Level 'INFO'
        return
    }

    Write-LogMessage -Message "GetSessions: There are $($sresult.results.Count) total sessions" -Level 'INFO'

    # Create custom objects for each session
    foreach ($item in $sresult.Results) {
        $sessions.Add([PSCustomObject]@{
                'Username'           = $item.NamesData.UserName
                'Pool Name'          = $item.NamesData.DesktopName
                'Machine Name'       = $item.NamesData.MachineorRDSServerName
                'Session Start Time' = $item.SessionData.StartTime
                'Display Protocol'   = $item.SessionData.SessionProtocol
                'Client Name'        = $item.NamesData.ClientName
                'Client Type'        = $item.NamesData.ClientType
                'Client Version'     = $item.NamesData.ClientVersion
                'Client IP'          = $item.NamesData.ClientAddress
                'Session Type'       = $item.SessionData.SessionType
                'Session State'      = $item.SessionData.SessionState
                'Location'           = $item.NamesData.SecurityGatewayLocation
                'Idle Duration'      = $item.SessionData.IdleDuration
            }
        )
    }

    # Return object for further processing
    return $sessions
}

function GetUsage {
    <#
.SYNOPSIS
    Retrieves usage statistics from Connection Servers in a VMware Horizon environment.

.DESCRIPTION
    Queries Horizon View API for ConnectionServerHealth via ConnectionServerHealth service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # Call the function and store the result
    $csusage = GetUsage

.EXAMPLE
    # Example: Filter connection servers with more than 50 connections
    $csusage | Where-Object { $_.'Connections' -gt 50 }

.EXAMPLE
    # Example: Filter connection servers with more than 20 composer connections
    $csusage | Where-Object { $_.'Composer Connections' -gt 20 }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetUsage: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold info
    $csusage = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        $usage = $hvservices.ConnectionServerHealth.ConnectionServerHealth_List()
    } catch {
        return
    }

    if (-not $usage -or $usage.count -eq 0) {
        Write-LogMessage -Message 'GetUsage: No Usage Data' -Level 'INFO'
        return
    }

    # Create custom objects for each connection server
    foreach ($u in $usage) {
        $csusage.Add([PSCustomObject]@{
                'Connection Server'        = $u.Name
                'Connections'              = $u.ConnectionData.NumConnections
                'Max Connections'          = $u.ConnectionData.NumConnectionsHigh
                'Composer Connections'     = $u.ConnectionData.NumViewComposerConnections
                'Max Composer Connections' = $u.ConnectionData.NumViewComposerConnectionsHigh
                'Tunneled Connections'     = $u.ConnectionData.NumTunneledSessions
            }
        )
    }

    # Return object for further processing
    return $csusage
}

function Logoff_User {
    <#
.SYNOPSIS
    Logs off a user session in VMware Horizon.

.DESCRIPTION
    This function logs off a specified user session in VMware Horizon using the View API services.

.PARAMETER HvServer
    The Horizon server connection object. If not provided, the function will attempt to retrieve it.

.PARAMETER SessionId
    The ID of the user session to be logged off.
    This parameter is mandatory and must not be null or empty.

.PARAMETER UserName
    The username of the user to be logged off.
    This parameter is optional and can be used for logging purposes.

.PARAMETER VDIName
    The name of the VDI associated with the user session.
    This parameter is optional and can be used for logging purposes.

.OUTPUTS
    A string indicating the result of the operation:
    'Logged Off' if the session was logged off successfully, or 'Failed to Log Off' if there was an error.

.EXAMPLE
    # Log off a user session
    Logoff_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Log off a user session using pipeline input
    $session | Logoff_User -UserName $username -VDIName $vdiname

.NOTES
    Author:         Soeren Kahr
    Version:        1.2.1
    Created:        2025-09-25
    Last Modified:  2025-11-15
#>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = 'ID for the session')]
        [Alias('Id')]
        [ValidateNotNullOrEmpty()]
        [VMware.Hv.SessionId]$SessionId,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional username')]
        [ValidateLength(1, 63)]
        [string]$UserName,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional VDI name')]
        [ValidateLength(1, 255)]
        [string]$VDIName
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Logoff_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'Logoff_User: SessionId is required.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_Logoff($SessionId)
            Write-LogMessage -Message "Logoff_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Logged Off'
            return $LastAction
        } catch {
            Write-LogMessage -Message "Failed to Logoff_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Log Off'
            return $LastAction
        }
    }
    end { }
}

function New-CreatePortGroup {
    <#
.SYNOPSIS
    Creates a new port group on a virtual switch on an ESXi host.

.DESCRIPTION
    Uses VMware PowerCLI to create a new port group with a specified VLAN ID on a selected virtual switch for a given ESXi host.

.PARAMETER CheckedHost
    The ESXi host on which the new port group should be created.

.PARAMETER NewPG
    The name of the new port group.

.PARAMETER NewPGVLAN
    The VLAN ID to assign to the new port group (1-4094).

.PARAMETER VSwitchName
    The virtual switch on the host where the port group should be created.

.EXAMPLE
    New-CreatePortGroup -CheckedHost "esxi01.domain.com" -NewPG "NewPortGroup" -NewPGVLAN 100 -VSwitchName "vSwitch0"

.NOTES
    Author:         Soeren Kahr
    Version:        1.6
    Created:        2024-06-30
    Last Modified:  2025-08-31
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$CheckedHost,

        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$NewPG,

        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 4094)]
        [int]$NewPGVLAN,

        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$VSwitchName
    )

    try {
        $vmHost = Get-VMHost -Name $CheckedHost -ErrorAction Stop
        $vSwitch = Get-VirtualSwitch -VMHost $vmHost -Name $VSwitchName -ErrorAction Stop

        $portGroup = New-VirtualPortGroup -VirtualSwitch $vSwitch -Name $NewPG -VLanId $NewPGVLAN -ErrorAction Stop
        Write-Verbose "Created port group '$($portGroup.Name)' with VLAN ID $($portGroup.VlanId) on host '$($vmHost.Name)' and switch '$($vSwitch.Name)'."

        return $portGroup
    } catch {
        Write-Error "Failed to create port group: $($_.Exception.Message)"
    }
}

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

function SendMessage_User {
    <#
.SYNOPSIS
    Sends a warning message to a user session in VMware Horizon.

.DESCRIPTION
    This function sends a warning message to a specified user session in VMware Horizon using the View API services.
    It allows customization of the message severity and content.

.PARAMETER HvServer
    The Horizon server connection object. If not provided, the function will attempt to retrieve it.

.PARAMETER SessionId
    The ID of the user session to be logged off.
    This parameter is mandatory and must not be null or empty.

.PARAMETER UserName
    The username of the user to be logged off.
    This parameter is optional and can be used for logging purposes.

.PARAMETER VDIName
    The name of the VDI associated with the user session.
    This parameter is optional and can be used for logging purposes.

.PARAMETER Severity
    The severity level of the message.
    Valid values are 'INFO', 'WARNING', and 'ERROR'. The default is 'ERROR'.

.PARAMETER Message
    The content of the message to be sent to the user.
    This parameter is optional and can be up to 500 characters long.

.OUTPUTS
    A string indicating the result of the operation:
    'Warned' if the message was sent successfully, or 'Detected' if there was an error.

.EXAMPLE
    # Send a warning message to a user session
    SendMessage_User -SessionId $sessionid -UserName $username -VDIName $vdiname -Severity $severity -Message $message

.EXAMPLE
    # Send a warning message to a user session using pipeline input
    $session | SendMessage_User -UserName $username -VDIName $vdiname -Severity $severity -Message $message

.NOTES
    Author:         Soeren Kahr
    Version:        1.2.1
    Created:        2025-09-25
    Last Modified:  2025-11-15
#>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = 'ID for the session')]
        [Alias('Id')]
        [ValidateNotNullOrEmpty()]
        [VMware.Hv.SessionId]$SessionId,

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
            HelpMessage = 'Message Severity level (INFO, WARNING, ERROR). Default is WARNING.')]
        [ValidateSet('INFO', 'WARNING', 'ERROR')]
        [string]$Severity = 'WARNING',

        [Parameter(Mandatory = $false,
            HelpMessage = 'The actual message to send. Default polite warning.')]
        [ValidateLength(0, 500)]
        [string]$Message
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'SendMessage_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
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
            Write-LogMessage -Message 'SendMessage_User: Message truncated to 500 characters due to API limitations' -Level 'INFO'
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'SendMessage_User: SessionId is required.' -Level 'ERROR'
            return
        }

        # Send the message
        try {
            $hvServices.session.Session_SendMessage($SessionId, $Severity, $Message)
            Write-LogMessage -Message "Sent warning to $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Warned'
            return $LastAction

        } catch {
            Write-LogMessage -Message "Failed to send warning to $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Warn'
            return $LastAction

        }
    }
    end { }
}

if (-not $script:SeverityMap) {
    $script:SeverityMap = @{
        'FAIL'    = 2
        'ERROR'   = 3
        'WARNING' = 4
        'UPDATE'  = 5
        'PASS'    = 6
        'INFO'    = 7
        'EULA'    = 8
    }
}

function Write-LogMessage {
    <#
.SYNOPSIS
    Logs messages with timestamps and categorized log levels, optionally writing to a log file.

.DESCRIPTION
    This function logs messages with a timestamp and a specified log level.
    It can output to the console and optionally write to a log file.
    The log message can also be saved as an object in either CSV or JSON Lines format.

.PARAMETER Message
    The actual log message describing the event

.PARAMETER Level
    The log level (INFO, WARNING, ERROR, etc.). Default is INFO.

.PARAMETER OutputFileName
    Optional full path to a log file where the message will be saved.

.PARAMETER Facility
    Syslog facility number (Defaults to 13, which is a log audit message).

.PARAMETER Tag
    This is the name of the application being logged (default is 'Powershell').

.PARAMETER ObjectOutFile
    Optional full path to a file where the log message object will be saved.

.PARAMETER ObjectFormat
    Format for the log message object output. Can be 'Csv' or 'JsonLines'.

.PARAMETER PassThru
    If specified, the function will return the log message object instead of just writing to the console

.EXAMPLE
    # Logs a message with INFO level to the console and the default log file.
    Write-LogMessage -Message "This is a test message" -Level "INFO"

.EXAMPLE
    # Logs an update message and saves the log message object in JSON Lines format to the specified file
    Write-LogMessage -Message "Update completed" -Level "UPDATE" -ObjectOutFile "C:\Logs\update.jsonl" -ObjectFormat "JsonLines"

.NOTES
    Author:         Soeren Kahr
    Version:        1.9
    Created:        2025-05-24
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [AllowEmptyString()]
        [AllowNull()]
        [string]$Message = '',

        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO' , 'WARNING' , 'ERROR' , 'EULA' , 'PASS' , 'FAIL' , 'UPDATE')]
        [string]$Level = 'INFO',

        [string]$OutputFileName,

        [ValidateRange(0, 23)]
        [int]$Facility = 13,

        [string]$Tag = 'Powershell',

        [string]$ObjectOutFile,

        [ValidateSet('Csv' , 'JsonLines')]
        [string]$ObjectFormat = 'JsonLines',

        [switch]$PassThru
    )

    # Find severity (fallback = 7/INFO)
    $Severity = if ($script:SeverityMap.ContainsKey($Level)) { $script:SeverityMap[$Level] } else { 7 }

    # PRI + syslog-line
    $Priority = ($Facility * 8) + $Severity
    $syslogTimestamp = (Get-Date).ToUniversalTime().ToString('MMM dd HH:mm:ss')
    $HostName = $env:COMPUTERNAME
    $SyslogText = "<$Priority> $syslogTimestamp $HostName $Tag`: $Message"

    # Human-readable line
    $now = Get-Date
    $timestamp = $now.ToString('MM-dd-yyyy HH:mm:ss')
    $line = "[$timestamp] [$Level/$Severity] $Message"

    # Output to console
    switch ($Level) {
        'INFO' { Write-Host $line -ForegroundColor White }
        'WARNING' { Write-Host $line -ForegroundColor Yellow }
        'ERROR' { Write-Host $line -ForegroundColor Red }
        'EULA' { Write-Host $line -ForegroundColor Cyan }
        'PASS' { Write-Host $line -ForegroundColor Gray }
        'FAIL' { Write-Host $line -ForegroundColor Yellow }
        'UPDATE' { Write-Host $line -ForegroundColor Green }
        default { Write-Host $line -ForegroundColor White }
    }

    # Write human-readable log entry to file
    $target = $OutputFileName
    if (-not $target -and $script:GlobalLogFile) { $target = $script:GlobalLogFile }
    if ($target) {
        try {
            $dir = Split-Path -Path $target -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) {
                New-Item -Path $dir -ItemType Directory -Force | Out-Null
            }
            $line | Out-File -FilePath $target -Append -Encoding UTF8
        } catch {
            Write-Host "[$timestamp] [ERROR/3] Failed to write to log file: $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    # Create object for syslog output
    $obj = [PSCustomObject]@{
        Level      = $Level
        Severity   = $Severity
        Facility   = $Facility
        Priority   = $Priority
        Message    = $Message
        Timestamp  = $now
        Text       = $line
        FilePath   = $target
        SyslogText = $SyslogText
    }

    # Default to jsonl
    if (-not $ObjectOutFile -and $script:GlobalObjectLogFile) {
        $ObjectOutFile = $script:GlobalObjectLogFile
        $ObjectFormat = 'JsonLines'
    }

    # Save object
    if ($ObjectOutFile) {
        try {
            $dir = Split-Path -Path $ObjectOutFile -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }

            switch ($ObjectFormat) {
                'Csv' {
                    if (Test-Path -LiteralPath $ObjectOutFile) {
                        $obj | Export-Csv -Path $ObjectOutFile -Append -NoTypeInformation -Encoding UTF8
                    } else {
                        $obj | Export-Csv -Path $ObjectOutFile -NoTypeInformation -Encoding UTF8
                    }
                }
                'JsonLines' {
                    $json = $obj | ConvertTo-Json -Compress
                    Add-Content -Path $ObjectOutFile -Value ($json + [Environment]::NewLine) -Encoding UTF8
                }
            }
        } catch {
            Write-Host "[$timestamp] [ERROR/3] Failed to write object file '$ObjectOutFile': $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    # Return object if -PassThru is specified
    if ($PassThru) {
        return $obj
    }
}
