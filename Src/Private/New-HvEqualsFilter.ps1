function New-HvEqualsFilter {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Creates a VMware.Hv.QueryFilterEquals for QueryService filtering.

.DESCRIPTION
    Validates inputs and returns a fully initialized QueryFilterEquals object.

.PARAMETER Member
    The entity member path to filter on (e.g., 'base.name', 'base.dnsName', 'base.desktop').

.PARAMETER Value
    The value to compare against.

.OUTPUTS
    VMware.Hv.QueryFilterEquals

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([VMware.Hv.QueryFilterEquals])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Member,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [object]$Value
    )

    try {
        $f = [VMware.Hv.QueryFilterEquals]::new()
        $f.memberName = $Member
        $f.value = $Value
        return $f
    } catch {
        Write-LogMessage -Message "New-HvEqualsFilter: failed to create filter for '$Member' : $($_.Exception.Message)" -Level 'FAIL'
    }
}
