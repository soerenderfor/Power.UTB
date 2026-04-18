function SendMessage_User {
    <#
.SYNOPSIS
    Sends a warning message to a user session in VMware Horizon.

.DESCRIPTION
    This function sends a warning message to a specified user session in VMware Horizon using the View API services.
    It allows customization of the message severity and content.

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

.PARAMETER Severity
    The severity level of the message.
    Valid values are 'INFO', 'WARNING', and 'ERROR'. The default is 'ERROR'.

.PARAMETER Message
    The content of the message to be sent to the user.
    This parameter is optional and can be up to 500 characters long.

.OUTPUTS
    A string indicating the result of the operation:
    'Warned' if the message was sent successfully, or 'Detected' if there was an error.

.EXAMPLE
    # Send a warning message to a user session
    SendMessage_User -SessionId $sessionid -UserName $username -VDIName $vdiname -Severity $severity -Message $message

.EXAMPLE
    # Send a warning message to a user session using pipeline input
    $session | SendMessage_User -UserName $username -VDIName $vdiname -Severity $severity -Message $message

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
        [string]$VDIName,

        # Message options
        [Parameter(Mandatory = $false,
            HelpMessage = 'Message Severity level (INFO, WARNING, ERROR). Default is WARNING.')]
        [ValidateSet('INFO', 'WARNING', 'ERROR')]
        [string]$Severity = 'WARNING',

        [Parameter(Mandatory = $false,
            HelpMessage = 'The actual message to send. Default polite warning.')]
        [ValidateLength(0, 500)]
        [string]$Message
    )

    begin {
        # Resolve API services
        $hvServices = Get-ViewAPIService -HvServer $HvServer
        if (-not $hvServices) {
            Write-LogMessage -Message 'SendMessage_User: Could not retrieve ViewApi services from connection object.' -Level 'ERROR'
            return
        }

        # Normalize/truncate message (PS 5.1 safe)
        $Message = $Message.Trim()
        if ([string]::IsNullOrEmpty($Message)) {
            $Message = 'Please save your work, you will be logged off shortly.'
        }

        # Truncate message if too long (Horizon API limitation)
        if ($Message.Length -gt 500) {
            $Message = $Message.Substring(0, 497) + '...'
            Write-LogMessage -Message 'SendMessage_User: Message truncated to 500 characters due to API limitations' -Level 'INFO'
        }
    }

    process {
        if (-not $SessionId) {
            Write-LogMessage -Message 'SendMessage_User: SessionId is required.' -Level 'ERROR'
            return
        }

        # Send the message
        try {
            $hvServices.session.Session_SendMessage($SessionId, $Severity, $Message)
            Write-LogMessage -Message "Sent warning to $UserName on $VDIName" -Level 'INFO'

            $LastAction = 'Warned'
            return $LastAction

        } catch {
            Write-LogMessage -Message "Failed to send warning to $UserName on $VDIName : $($_.Exception.Message)" -Level 'FAIL'

            $LastAction = 'Failed to Warn'
            return $LastAction

        }
    }
    end { }
}
