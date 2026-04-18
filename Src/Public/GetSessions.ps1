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
