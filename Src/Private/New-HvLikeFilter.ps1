function New-HvLikeFilter {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Creates a VMware.Hv.QueryFilterLike with PowerShell wildcard conversion.

.DESCRIPTION
    Converts PowerShell '*' and '?' to SQL-like '%' and '_', and escapes existing '%' and '_'.

.PARAMETER Member
    The entity member path (e.g., 'base.name', 'base.dnsName').

.PARAMETER Pattern
    PowerShell-like pattern (supports '*' and '?').

.OUTPUTS
    VMware.Hv.QueryFilterLike

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([VMware.Hv.QueryFilterLike])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Member,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Pattern
    )

    # Escape existing SQL-like wildcards, then translate PS wildcards
    $p = $Pattern.Replace('%', '[%]').Replace('_', '[_]')
    $p = $p.Replace('*', '%').Replace('?', '_')

    try {
        $f = [VMware.Hv.QueryFilterLike]::new()
        $f.memberName = $Member
        $f.value = $p
        return $f
    } catch {
        Write-LogMessage -Message "New-HvLikeFilter: failed to create LIKE filter for '$Member' with pattern '$Pattern' : $($_.Exception.Message)" -Level 'FAIL'
    }
}
