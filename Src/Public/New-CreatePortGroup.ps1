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
