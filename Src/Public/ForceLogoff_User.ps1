function ForceLogoff_User {
    <#
.SYNOPSIS
    Forces a user session to log off in VMware Horizon.

.DESCRIPTION
    This function forces a specified user session to log off in VMware Horizon using the View API services.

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
    'Forced Logged Off' if the session was logged off successfully, or 'Failed to Force Log Off' if there was an error.

.EXAMPLE
    # Force log off a user session
    ForceLogoff_User -SessionId $sessionid -UserName $username -VDIName $vdiname

.EXAMPLE
    # Force log off a user session using pipeline input
    $session | ForceLogoff_User -UserName $username -VDIName $vdiname

.NOTES
    Author:         Soeren Kahr
    Version:        1.1.1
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
            Write-LogMessage -Message 'ForceLogoff_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'ForceLogoff_User: SessionId is required and cannot be null or empty.' -Level 'ERROR'
            return
        }

        try {
            $hvServices.session.Session_LogoffForced($SessionId)
            Write-LogMessage -Message "ForceLogoff_User: $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Forced Logged Off'
            return $LastAction

        } catch {
            Write-LogMessage -Message "Failed to ForceLogoff_User: $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Force Log Off'
            return $LastAction

        }
    }
    end { }
}
