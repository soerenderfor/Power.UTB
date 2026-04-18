function Get-StoredCredential {
    <#
.SYNOPSIS
    Retrieves or creates stored credentials securely using .clixml files.

.DESCRIPTION
    This function manages credentials used for authentication with systems such as ESXi, vCenter, HCX, or Horizon.
    If a credential file exists in the specified directory, it is imported.
    If not-or if importing fails-the function prompts the user for credentials
    and stores them securely in a .clixml file for future use.
    This ensures consistent and secure automation without storing plain-text passwords.

    Optionally, the -ForceNew switch allows users to prompt for fresh credentials and overwrite the existing file.

.PARAMETER CredentialDirectory
    The full path to the directory where the credential file is stored or should be created.

.PARAMETER CredentialName
    The name of the credential file (without the .clixml extension). Default is 'ConnectCreds'.

.PARAMETER ForceNew
    Forces a new credential prompt and overwrites the existing file if it exists.

.EXAMPLE
    # Loads the credentials from C:\Scripts\Creds\vCenter.clixml or prompts to create them if not present.
    Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -CredentialName "vCenter"

.EXAMPLE
    # Prompts for new credentials and overwrites the existing ConnectCreds.clixml file.
    Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -ForceNew

.NOTES
    Author:         Soeren Kahr
    Version:        1.6
    Created:        2024-11-06
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true,
            HelpMessage = 'Directory path to store or retrieve the credential file')]
        [ValidateNotNullOrEmpty()]
        [string]$CredentialDirectory,

        [Parameter(Mandatory = $false,
            HelpMessage = 'Name of the credential file (without extension)')]
        [ValidateNotNullOrEmpty()]
        [string]$CredentialName = 'ConnectCreds',

        [Parameter(Mandatory = $false,
            HelpMessage = 'Force prompt for new credentials and overwrite existing file')]
        [switch]$ForceNew
    )

    $CredentialFilePath = Join-Path -Path $CredentialDirectory -ChildPath "$CredentialName.clixml"

    if ($ForceNew -or -not (Test-Path -Path $CredentialFilePath)) {
        if (-not (Test-Path -Path $CredentialDirectory)) {
            [void](New-Item -ItemType Directory -Path $CredentialDirectory -Force)
            Write-LogMessage -Message "Forced to create credential directory: $CredentialDirectory" -Level 'INFO'
        }
        $creds = Get-Credential
        try {
            $creds | Export-Clixml -Path $CredentialFilePath
            Write-LogMessage -Message "Credential $CredentialName stored successfully." -Level 'INFO'
        } catch {
            Write-LogMessage -Message "Failed to save credentials to: $CredentialFilePath : $($_.Exception.Message)" -Level 'FAIL'
        }
    } else {
        try {
            $creds = Import-Clixml -Path $CredentialFilePath
            if (-not ($creds -is [System.Management.Automation.PSCredential])) {
                throw 'Invalid credential object'
            }
            Write-LogMessage -Message "Retrieved credential for user: $($creds.UserName) from $CredentialFilePath" -Level 'INFO'
        } catch {
            Write-LogMessage -Message 'Failed to import valid credentials. Prompting for new credentials...' -Level 'WARNING'
            $creds = Get-Credential
            try {
                $creds | Export-Clixml -Path $CredentialFilePath
                Write-LogMessage -Message "Credential $CredentialName stored successfully after recovery." -Level 'INFO'
            } catch {
                Write-LogMessage -Message "Failed to save new credentials to: $CredentialFilePath : $($_.Exception.Message)" -Level 'FAIL'
            }
        }
    }

    return $creds
}
