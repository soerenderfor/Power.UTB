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
