function Get-VMToolsRunningStatus {
    <#
.SYNOPSIS
    Checks if VMware Tools are continuously running for a minimum time on a VM.

.DESCRIPTION
    Waits until VMware Tools status is 'guestToolsRunning' continuously for at least 5 minutes.
    Times out after a configurable timeout (default 10 minutes).

.PARAMETER vmView
    The virtual machine view object to check.

.PARAMETER TimeoutMinutes
    How long to wait in total before giving up. Default: 10 minutes.

.PARAMETER StableMinutes
    How long VMware Tools must run continuously before success. Default: 5 minutes.

.EXAMPLE
    Get-VMToolsRunningStatus -vmView $vmView

.NOTES
    Author:         Soeren Kahr
    Version:        1.5
    Created:        2024-06-30
    Last Modified:  2025-07-31
#>
    [CmdletBinding()]
    [OutputType([Boolean])]
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        [Vmware.Vim.VirtualMachine]$vmView,

        [int]$TimeoutMinutes = 10,
        [int]$StableMinutes = 5
    )

    Write-Verbose "Checking VMware Tools status on '$($vmView.Name)'"
    $timeout = [DateTime]::Now.AddMinutes($TimeoutMinutes)
    $toolsRunning = $false
    $startRunningTime = $null

    while ([DateTime]::Now -lt $timeout) {
        $vmView.UpdateViewData('Guest.ToolsRunningStatus')
        $VMToolStatus = $vmView.Guest.ToolsRunningStatus

        if ($VMToolStatus -eq 'guestToolsRunning') {
            if (-not $startRunningTime) {
                $startRunningTime = [DateTime]::Now
                Write-Verbose "VMware Tools is now running on '$($vmView.Name)'"
            }

            if ([DateTime]::Now -ge $startRunningTime.AddMinutes($StableMinutes)) {
                $toolsRunning = $true
                break
            }
        } else {
            if ($startRunningTime) {
                Write-Verbose "VMware Tools stopped on '$($vmView.Name)', resetting timer"
            } else {
                Write-Verbose "Waiting for VMware Tools to start on '$($vmView.Name)'"
            }
            $startRunningTime = $null
        }

        Start-Sleep -Seconds 10
    }

    if ($toolsRunning) {
        Write-Verbose "VMware Tools ran continuously for $StableMinutes minutes on '$($vmView.Name)'"
        return $true
    } else {
        Write-Verbose "Timeout: VMware Tools did not run continuously for $StableMinutes minutes"
        return $false
    }
}
