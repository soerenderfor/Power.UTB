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
