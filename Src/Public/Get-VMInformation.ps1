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
