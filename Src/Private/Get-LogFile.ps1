function Get-LogFile {
    <#
.SYNOPSIS
    Helper function - Write-LogMessage

    Retrieves the global log file path.

.DESCRIPTION
    This function returns the path of the global log file where log messages are written.

.EXAMPLE
    Get-LogFile
    Retrieves the path of the global log file set by Enable-Log or Set-LogFile.

.NOTES
    Author:         Soeren Kahr
    Version:        1.0
    Created:        2025-08-12
    Last Modified:  2025-08-21
#>
    [CmdletBinding()]
    param()
    return $script:GlobalLogFile
}
