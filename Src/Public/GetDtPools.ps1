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
