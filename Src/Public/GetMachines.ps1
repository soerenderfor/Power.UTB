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
