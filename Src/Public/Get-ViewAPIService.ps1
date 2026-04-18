function Get-ViewAPIService {
    <#
.SYNOPSIS
    Retrieves the View API service (ExtensionData) from the Horizon server connection.

.DESCRIPTION
    Returns the ExtensionData of a connected Horizon View server
    either passed as a parameter or from the default global connection.

.PARAMETER HvServer
    Optional. A ViewServerImpl object representing a connected Horizon server.

.OUTPUTS
    ViewAPI ExtensionData object, or $null if not connected or invalid.

.NOTES
    Get-ViewAPIService function is orginally part of VMware.Hv.Helper module.

    This version has been modified to fit into the Power.UTB module.

    Aurhor:         Soeren Kahr
    Version:        1.4 (modified version from VMware.Hv.Helper)
    Created:        2025-06-08
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [object]$HvServer
    )

    # If server is passed as parameter
    if ($HvServer) {
        if ($HvServer.GetType().Name -ne 'ViewServerImpl') {
            Write-LogMessage -Message "Expected HvServer type is 'ViewServerImpl', but received: [$($HvServer.GetType().Name)]" -Level 'ERROR'
            return $null
        }

        if (-not $HvServer.IsConnected) {
            Write-LogMessage -Message 'HvServer is not connected.' -Level 'ERROR'
            return $null
        }

        return $HvServer.ExtensionData
    }

    # Fallback to default global HV server
    if ($global:DefaultHVServers -and $global:DefaultHVServers.Count -gt 0) {
        $default = $global:DefaultHVServers[0]

        if ($default.IsConnected) {
            return $default.ExtensionData
        } else {
            Write-LogMessage -Message 'Default Horizon server is not connected.' -Level 'ERROR'
            return $null
        }
    }

    Write-LogMessage -Message 'No Horizon server connection available.' -Level 'ERROR'
    return $null
}
