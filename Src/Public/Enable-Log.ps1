function Enable-Log {
    <#
.SYNOPSIS
    Initializes classic text log + default JSONL object log. Removes old logs.

.DESCRIPTION
    Creates a 'Logs' folder in the same directory as the script.
    The log file is named after the script name + date + time.
    Deletes log files older than a configurable number of days.

.PARAMETER RetentionDays
    Days to keep logs (both .log and .jsonl). Default 45.
    Valid range is 1 to 1827 days (5 years). If set to 0, logs will not be deleted.

.PARAMETER LogRoot
    Root folder for logs. Default is the script's directory. If specified, this will override the script's directory.

.EXAMPLE
    # Initializes logging with a retention period of 14 days.
    Enable-Log -RetentionDays 14

.EXAMPLE
    # Initializes logging in the specified directory "C:\MyLogs" with a retention period of 30 days.
    Enable-Log -LogRoot "C:\MyLogs" -RetentionDays 30

.EXAMPLE
    # Initializes logging in the specified directory "C:\Logs".
    Enable-Log -LogRoot "C:\Logs"

.NOTES
    Author:         Soeren Kahr
    Version:        1.3
    Created:        2025-08-07
    Last Modified:  2025-08-21
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [ValidateRange(1, 1827)]
        [int]$RetentionDays = 45,

        [Parameter(Mandatory = $false)]
        [string]$LogRoot
    )

    # Find the script that called this function
    $callerScriptPath = (Get-PSCallStack | Where-Object {
            $_.Command -notlike '*Enable-Log*' -and $_.ScriptName
        } | Select-Object -First 1 -ExpandProperty ScriptName)

    # If we have a caller script, use its directory as base
    if ($callerScriptPath -and (Test-Path -LiteralPath $callerScriptPath)) {
        $baseDir = Split-Path -Path $callerScriptPath
        $scriptName = [IO.Path]::GetFileNameWithoutExtension($callerScriptPath)
    } else {
        $baseDir = $env:TEMP
        $scriptName = 'InteractiveSession'
    }

    # If LogRoot is specified, has 1. priority
    if ($LogRoot) { $baseDir = $LogRoot }

    $timestamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $logDir = Join-Path -Path $baseDir -ChildPath 'Logs'
    $objDir = Join-Path -Path $baseDir -ChildPath 'StructuredLogs'

    foreach ($d in @($logDir, $objDir)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -Path $d -ItemType Directory -Force | Out-Null
        }
    }

    $logFile = Join-Path -Path $logDir -ChildPath "$scriptName-$timestamp.log"
    $jsonlFile = Join-Path -Path $objDir -ChildPath "$scriptName-$timestamp.jsonl"

    # Set-LogFile function is in private folder
    Set-LogFile -Path $logFile
    $script:GlobalObjectLogFile = $jsonlFile

    Write-LogMessage -Message "Log file initialized: $logFile" -Level INFO
    Write-LogMessage -Message "Object log initialized: $jsonlFile" -Level INFO

    try {
        $cutoff = (Get-Date).AddDays(-$RetentionDays)

        Get-ChildItem -Path $logDir -Filter "$scriptName-*.log" -ErrorAction SilentlyContinue |
            Where-Object LastWriteTime -LT $cutoff |
            ForEach-Object {
                Remove-Item -Path $_.FullName -Force
                Write-LogMessage -Message "Removed old log file: $($_.FullName)" -Level INFO
            }

        Get-ChildItem -Path $objDir -Filter "$scriptName-*.jsonl" -ErrorAction SilentlyContinue |
            Where-Object LastWriteTime -LT $cutoff |
            ForEach-Object {
                Remove-Item -Path $_.FullName -Force
                Write-LogMessage -Message "Removed old object log: $($_.FullName)" -Level INFO
            }
    } catch {
        Write-LogMessage -Message "Failed to remove old logs: $($_.Exception.Message)" -Level FAIL
    }

    return $logFile
}
