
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
