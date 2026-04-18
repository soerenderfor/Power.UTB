function Disconnect_User {
    <#
.SYNOPSIS
    Disconnects a user session in VMware Horizon.

.DESCRIPTION
    This function disconnects a specified user session in VMware Horizon using the View API services.

.PARAMETER HvServer
    The Horizon server connection object. If not provided, the function will attempt to retrieve it.

.PARAMETER SessionId
    The ID of the user session to be logged off.
    This parameter is mandatory and must not be null or empty.

.PARAMETER UserName
    The username of the user to be logged off.
    This parameter is optional and can be used for logging purposes.

.PARAMETER VDIName
    The name of the VDI associated with the user session.
    This parameter is optional and can be used for logging purposes.

.OUTPUTS
    A string indicating the result of the operation:
    'Disconnected' if the session was disconnected successfully, or 'Failed to Disconnect' if there was an error.

.EXAMPLE
    # Disconnect a user session
    Disconnect_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Disconnect a user session using pipeline input
    $session | Disconnect_User -UserName $username -VDIName $vdiname

.NOTES
    Author:         Soeren Kahr
    Version:        1.2.1
    Created:        2025-09-25
    Last Modified:  2025-11-15
#>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $false)]
        $HvServer = $null,

        [Parameter(Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true,
            HelpMessage = 'ID for the session')]
        [Alias('Id')]
        [ValidateNotNullOrEmpty()]
        [VMware.Hv.SessionId]$SessionId,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional username')]
        [ValidateLength(1, 63)]
        [string]$UserName,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Optional VDI name')]
        [ValidateLength(1, 255)]
        [string]$VDIName
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'Disconnect_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'Disconnect_User: SessionId parameter is required.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_Disconnect($SessionId)
            Write-LogMessage -Message "Disconnect_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Disconnected'
            return $LastAction
            #return '{0}' -f 'Disconnected'
        } catch {
            Write-LogMessage -Message "Failed to Disconnect_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Disconnect'
            return $LastAction
            #return '{0}' -f 'Failed to Disconnect'
        }
    }
    end { }
}
