function Get-ParameterValue {
    <#
.SYNOPSIS
    Helper function - Find-HVMachine

    Returns the first non-null, non-empty value for any of the given keys in a hashtable.

.DESCRIPTION
    Iterates the provided Keys (in order) and returns the first value found in Hash that is not:
        - $null
        - an empty/whitespace-only string
        - an empty collection (Count -eq 0)
    Hashtable key lookup in PowerShell is case-insensitive by default.

.PARAMETER Hash
    The hashtable (or IDictionary) to search.

.PARAMETER Keys
    Keys to test in order; the first usable value is returned.

.PARAMETER Default
    Optional default value to return when nothing matches (otherwise returns $null).

.OUTPUTS
    System.Object

.NOTES
    Author:   Soeren Kahr
    Version:  1.0
    Created:  2025-08-18
    Updated:  2025-08-18
#>
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$Hash,

        [Parameter(Mandatory)]
        [string[]]$Keys,

        [Parameter()]
        [object]$Default = $null
    )

    foreach ($k in $Keys) {
        if ($Hash.Contains($k)) {
            $v = $Hash[$k]

            # Null
            if ($null -eq $v) { continue }

            # Empty string or whitespace
            if ($v -is [string]) {
                if ([string]::IsNullOrWhiteSpace($v)) { continue }
                return $v
            }

            # Empty collection
            if ($v -is [System.Collections.ICollection]) {
                if ($v.Count -eq 0) { continue }
                return $v
            }

            # Any other non-null value
            return $v
        }
    }

    return $Default
}
