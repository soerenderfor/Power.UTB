function Set-LogFile {
    <#
.SYNOPSIS
    Helper function - Write-LogMessage

    Sets the global log file path for logging messages.

.DESCRIPTION
    This function sets the global log file path where log messages will be written.

.PARAMETER Path
    The full path to the log file. If the directory does not exist, it will be created.

.PARAMETER PassThru
    If specified, the function returns the path of the log file after setting it.

.EXAMPLE
    Set-LogFile -Path "C:\Logs\app.log"

    Sets the global log file path to "C:\Logs\app.log". All subsequent log messages will be written to this file.

.NOTES
    Author:         Soeren Kahr
    Version:        1.1
    Created:        2025-08-04
    Last Modified:  2025-08-21
#>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory = $false)]
        [switch]$PassThru
    )

    try {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
    } catch {
        throw "Invalid path: '$Path' - $($_.Exception.Message)"
    }

    $dir = Split-Path -Path $fullPath -Parent

    try {
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -Path $dir -ItemType Directory -Force | Out-Null
        }
    } catch {
        throw "Failed to create directory '$dir' - $($_.Exception.Message)"
    }

    if ($PSCmdlet.ShouldProcess($fullPath, 'Set global log file')) {
        try {
            if (-not (Test-Path -LiteralPath $fullPath)) {
                New-Item -Path $fullPath -ItemType File -Force | Out-Null
            }
        } catch {
            throw "Failed to create log file '$fullPath' - $($_.Exception.Message)"
        }

        $script:GlobalLogFile = $fullPath
    }

    if ($PassThru) { return $script:GlobalLogFile }
}
