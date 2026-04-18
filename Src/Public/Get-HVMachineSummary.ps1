function Get-HVMachineSummary {
    <#
.SYNOPSIS
    Query Horizon machines by pool, name, DNS, or state and return concise summaries.

.DESCRIPTION
    Wraps Find-HVMachine (MachineNamesView) with simple guardrails:
        - Requires at least one filter (PoolName/MachineName/DnsName/State) to avoid "return everything".
        - Uses named parameters to call Find-HVMachine.
        - Emits verbose diagnostics (no Write-Host).
        - Optionally writes the result to JSON.
    Returns an array (may be empty). Never $null.

.PARAMETER HvServer
    Horizon API connection from Connect-HVServer. Optional.

.PARAMETER PoolName
    Desktop pool system name to filter on.

.PARAMETER MachineName
    Machine display name to filter on. Wildcards supported by Find-HVMachine.

.PARAMETER DnsName
    DNS/FQDN to filter on. Wildcards supported by Find-HVMachine.

.PARAMETER State
    Basic state to filter on (e.g. AVAILABLE, CONNECTED, ERROR, ...).

.PARAMETER SuppressInfo
    If set, suppress warning when no machines are found.

.PARAMETER JsonFilePath
    Optional path to write the result as UTF-8 JSON.

.EXAMPLE
    Get-HVMachineSummary -PoolName 'WIN10POOL' -State CONNECTED -Verbose

.EXAMPLE
    Get-HVMachineSummary -DnsName 'w10-*' -JsonFilePath 'out\machines.json'

.OUTPUTS
    object[]   (MachineNamesView[])

.NOTES
    Author:         Soeren Kahr
    Version:        2.1
    Created:        2025-08-22
    Last Modified:  2025-09-18
#>
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter()]
        $HvServer = $null,

        [Parameter()]
        [string]$PoolName,

        [Parameter()]
        [string]$MachineName,

        [Parameter()]
        [string]$DnsName,

        [Parameter()]
        [ValidateSet('PROVISIONING', 'PROVISIONING_ERROR', 'WAIT_FOR_AGENT', 'CUSTOMIZING',
            'DELETING', 'MAINTENANCE', 'ERROR', 'PROVISIONED', 'AGENT_UNREACHABLE', 'UNASSIGNED_USER_CONNECTED',
            'CONNECTED', 'UNASSIGNED_USER_DISCONNECTED', 'DISCONNECTED', 'AGENT_ERR_STARTUP_IN_PROGRESS',
            'AGENT_ERR_DISABLED', 'AGENT_ERR_INVALID_IP', 'AGENT_ERR_NEED_REBOOT', 'AGENT_ERR_PROTOCOL_FAILURE',
            'AGENT_ERR_DOMAIN_FAILURE', 'AGENT_CONFIG_ERROR', 'ALREADY_USED', 'AVAILABLE', 'IN_PROGRESS', 'DISABLED',
            'DISABLE_IN_PROGRESS', 'VALIDATING', 'UNKNOWN')]
        [string]$State,

        [Parameter()]
        [string]$JsonFilePath,

        [Parameter()]
        [bool]$SuppressInfo = $true
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'Get-HVMachineSummary: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # Guard: avoid accidental full-scan without filters
    $hasFilter = $PSBoundParameters.ContainsKey('PoolName') -or
    $PSBoundParameters.ContainsKey('MachineName') -or
    $PSBoundParameters.ContainsKey('DnsName') -or
    $PSBoundParameters.ContainsKey('State')

    if (-not $hasFilter) {
        if (-not $SuppressInfo) {
            Write-LogMessage -Message 'No filters provided. Specify at least one of -PoolName, -MachineName, -DnsName, or -State.' -Level 'WARNING'
        }
        return @()
    }

    Write-Verbose ('Querying with filters: {0}' -f (
            (@('PoolName', 'MachineName', 'DnsName', 'State') |
                Where-Object { $PSBoundParameters.ContainsKey($_) } |
                ForEach-Object { "$_=$($PSBoundParameters[$_])" }) -join '; '
        ))

    # Call the lightweight finder using named parameters
    $list = @()
    try {
        $list = Find-HVMachine -HvServer $HvServer `
            -PoolName $PoolName -MachineName $MachineName `
            -DnsName $DnsName -State $State
    } catch {
        Write-LogMessage -Message "Get-HVMachineSummary: Find-HVMachine failed: $($_.Exception.Message)" -Level 'FAIL'
        return @()
    }

    # Normalize output to array & optionally warn
    if (-not $list -or $list.Count -eq 0) {
        if (-not $SuppressInfo) {
            Write-Verbose 'Get-HVMachineSummary: No machines matched.'
            Write-LogMessage -Message 'No machine(s) found.' -Level 'WARNING'
        }
        $list = @()
    }

    # Optional JSON export
    if ($PSBoundParameters.ContainsKey('JsonFilePath') -and $JsonFilePath) {
        try {
            $dir = Split-Path -Path $JsonFilePath -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
            $list | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $JsonFilePath -Encoding utf8
            Write-Verbose ('Wrote JSON: {0}' -f $JsonFilePath)
        } catch {
            Write-Warning ("Failed to write JSON file '{0}': {1}" -f $JsonFilePath, $_.Exception.Message)
        }
    }

    return @($list)
}
