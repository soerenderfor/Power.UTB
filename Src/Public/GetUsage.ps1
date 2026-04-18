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
