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
