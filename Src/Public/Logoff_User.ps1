function Logoff_User {
    <#
.SYNOPSIS
    Logs off a user session in VMware Horizon.

.DESCRIPTION
    This function logs off a specified user session in VMware Horizon using the View API services.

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
    'Logged Off' if the session was logged off successfully, or 'Failed to Log Off' if there was an error.

.EXAMPLE
    # Log off a user session
    Logoff_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Log off a user session using pipeline input
    $session | Logoff_User -UserName $username -VDIName $vdiname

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
            Write-LogMessage -Message 'Logoff_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'Logoff_User: SessionId is required.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_Logoff($SessionId)
            Write-LogMessage -Message "Logoff_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Logged Off'
            return $LastAction
        } catch {
            Write-LogMessage -Message "Failed to Logoff_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Log Off'
            return $LastAction
        }
    }
    end { }
}
