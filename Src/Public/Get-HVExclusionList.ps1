function Get-HVExclusionList {
    <#
.SYNOPSIS
    Loads and normalizes excluded pools/users from a CSV.
.DESCRIPTION
    CSV must have headers: Pool, User (either/both may be present).
    Returns a hashtable with two HashSet[string] (case-insensitive).
#>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $result = @{
        Pools = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        Users = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    }

    if (-not (Test-Path $Path)) {
        Write-LogMessage -Message "Exclusion CSV not found: $Path" -Level 'WARNING'
        return $result
    }

    try {
        $csv = Import-Csv -Path $Path
    } catch {
        Write-LogMessage -Message "Failed to read exclusions CSV: $($_.Exception.Message)" -Level 'ERROR'
        return $result
    }

    foreach ($row in $csv) {
        if ($row.Pool) {
            $p = $row.Pool.Trim()
            if ($p) { [void]$result.Pools.Add($p.ToLower()) }
        }
        if ($row.User) {
            $u = $row.User.Trim()
            if ($u) { [void]$result.Users.Add($u.ToLower()) }
        }
    }

    Write-LogMessage -Message "Loaded exclusions. Pools: $($result.Pools.Count) | Users: $($result.Users.Count)" -Level 'INFO'
    return $result
}
