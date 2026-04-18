# Global severity map in modul-scope (create only once)
if (-not $script:SeverityMap) {
    $script:SeverityMap = @{
        'FAIL'    = 2
        'ERROR'   = 3
        'WARNING' = 4
        'UPDATE'  = 5
        'PASS'    = 6
        'INFO'    = 7
        'EULA'    = 8
    }
}

function Write-LogMessage {
    <#
.SYNOPSIS
    Logs messages with timestamps and categorized log levels, optionally writing to a log file.

.DESCRIPTION
    This function logs messages with a timestamp and a specified log level.
    It can output to the console and optionally write to a log file.
    The log message can also be saved as an object in either CSV or JSON Lines format.

.PARAMETER Message
    The actual log message describing the event

.PARAMETER Level
    The log level (INFO, WARNING, ERROR, etc.). Default is INFO.

.PARAMETER OutputFileName
    Optional full path to a log file where the message will be saved.

.PARAMETER Facility
    Syslog facility number (Defaults to 13, which is a log audit message).

.PARAMETER Tag
    This is the name of the application being logged (default is 'Powershell').

.PARAMETER ObjectOutFile
    Optional full path to a file where the log message object will be saved.

.PARAMETER ObjectFormat
    Format for the log message object output. Can be 'Csv' or 'JsonLines'.

.PARAMETER PassThru
    If specified, the function will return the log message object instead of just writing to the console

.EXAMPLE
    # Logs a message with INFO level to the console and the default log file.
    Write-LogMessage -Message "This is a test message" -Level "INFO"

.EXAMPLE
    # Logs an update message and saves the log message object in JSON Lines format to the specified file
    Write-LogMessage -Message "Update completed" -Level "UPDATE" -ObjectOutFile "C:\Logs\update.jsonl" -ObjectFormat "JsonLines"

.NOTES
    Author:         Soeren Kahr
    Version:        1.9
    Created:        2025-05-24
    Last Modified:  2025-10-05
#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [AllowEmptyString()]
        [AllowNull()]
        [string]$Message = '',

        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO' , 'WARNING' , 'ERROR' , 'EULA' , 'PASS' , 'FAIL' , 'UPDATE')]
        [string]$Level = 'INFO',

        [string]$OutputFileName,

        [ValidateRange(0, 23)]
        [int]$Facility = 13,

        [string]$Tag = 'Powershell',

        [string]$ObjectOutFile,

        [ValidateSet('Csv' , 'JsonLines')]
        [string]$ObjectFormat = 'JsonLines',

        [switch]$PassThru
    )

    # Find severity (fallback = 7/INFO)
    $Severity = if ($script:SeverityMap.ContainsKey($Level)) { $script:SeverityMap[$Level] } else { 7 }

    # PRI + syslog-line
    $Priority = ($Facility * 8) + $Severity
    $syslogTimestamp = (Get-Date).ToUniversalTime().ToString('MMM dd HH:mm:ss')
    $HostName = $env:COMPUTERNAME
    $SyslogText = "<$Priority> $syslogTimestamp $HostName $Tag`: $Message"

    # Human-readable line
    $now = Get-Date
    $timestamp = $now.ToString('MM-dd-yyyy HH:mm:ss')
    $line = "[$timestamp] [$Level/$Severity] $Message"

    # Output to console
    switch ($Level) {
        'INFO' { Write-Host $line -ForegroundColor White }
        'WARNING' { Write-Host $line -ForegroundColor Yellow }
        'ERROR' { Write-Host $line -ForegroundColor Red }
        'EULA' { Write-Host $line -ForegroundColor Cyan }
        'PASS' { Write-Host $line -ForegroundColor Gray }
        'FAIL' { Write-Host $line -ForegroundColor Yellow }
        'UPDATE' { Write-Host $line -ForegroundColor Green }
        default { Write-Host $line -ForegroundColor White }
    }

    # Write human-readable log entry to file
    $target = $OutputFileName
    if (-not $target -and $script:GlobalLogFile) { $target = $script:GlobalLogFile }
    if ($target) {
        try {
            $dir = Split-Path -Path $target -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) {
                New-Item -Path $dir -ItemType Directory -Force | Out-Null
            }
            $line | Out-File -FilePath $target -Append -Encoding UTF8
        } catch {
            Write-Host "[$timestamp] [ERROR/3] Failed to write to log file: $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    # Create object for syslog output
    $obj = [PSCustomObject]@{
        Level      = $Level
        Severity   = $Severity
        Facility   = $Facility
        Priority   = $Priority
        Message    = $Message
        Timestamp  = $now
        Text       = $line
        FilePath   = $target
        SyslogText = $SyslogText
    }

    # Default to jsonl
    if (-not $ObjectOutFile -and $script:GlobalObjectLogFile) {
        $ObjectOutFile = $script:GlobalObjectLogFile
        $ObjectFormat = 'JsonLines'
    }

    # Save object
    if ($ObjectOutFile) {
        try {
            $dir = Split-Path -Path $ObjectOutFile -Parent
            if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }

            switch ($ObjectFormat) {
                'Csv' {
                    if (Test-Path -LiteralPath $ObjectOutFile) {
                        $obj | Export-Csv -Path $ObjectOutFile -Append -NoTypeInformation -Encoding UTF8
                    } else {
                        $obj | Export-Csv -Path $ObjectOutFile -NoTypeInformation -Encoding UTF8
                    }
                }
                'JsonLines' {
                    $json = $obj | ConvertTo-Json -Compress
                    Add-Content -Path $ObjectOutFile -Value ($json + [Environment]::NewLine) -Encoding UTF8
                }
            }
        } catch {
            Write-Host "[$timestamp] [ERROR/3] Failed to write object file '$ObjectOutFile': $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    # Return object if -PassThru is specified
    if ($PassThru) {
        return $obj
    }
}
