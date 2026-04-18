function GetCSInfo {
    <#
.SYNOPSIS
    Retrieves information about all Horizon View Connection Servers.

.DESCRIPTION
    Queries Horizon View API for ConnectionServerHealth via ConnectionServerHealth service.

.PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.

.OUTPUTS
    System.Collections.Generic.List[PSCustomObject]

.EXAMPLE
    # # Call the function and store the result
    $csinfo = GetCSInfo

.EXAMPLE
    # Filters the connection servers by name.
    $csinfo | Where-Object { $_.'Connection Server' -eq 'cs1.domain.local' }

.EXAMPLE
    # Filters the connection servers by status.
    $csinfo | Where-Object { $_.Status -ne 'OK' }

.EXAMPLE
    # Filters the connection servers by version.
    $csinfo | Where-Object { $_.Version -lt '8' }

.EXAMPLE
    # Filters the connection servers by certificate health.
    $csinfo | Where-Object { -not $_.'Certificate Health' }

.NOTES
    Author:         Soeren Kahr
    Version:        1.2
    Created:        2025-08-30
    Last Modified:  2025-09-12
#>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null
    )

    # Resolve API services
    $hvServices = Get-ViewAPIService -HvServer $HvServer
    if (-not $hvServices) {
        Write-LogMessage -Message 'GetCSInfo: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
        return
    }

    # PSCustomObject to hold connection server info
    $csinfo = [System.Collections.Generic.List[PSCustomObject]]::new()

    try {
        $cs = $hvservices.ConnectionServerHealth.ConnectionServerHealth_List()
    } catch {
        return
    }

    if (-not $cs -or $cs.Count -eq 0) {
        Write-LogMessage -Message 'GetCSInfo: No Connection Servers found' -Level 'INFO'
        return
    }

    # Create custom objects for each connection server
    foreach ($c in $cs) {
        $csinfo.Add([PSCustomObject]@{
                'Connection Server'  = $c.Name
                'Status'             = $c.Status
                'Version'            = $c.Version
                'Certificate Health' = $c.CertificateHealth.Valid
            }
        )
    }

    # Return object for further processing
    return $csinfo
}
