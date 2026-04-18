---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Write-LogMessage

## SYNOPSIS
Logs messages with timestamps and categorized log levels, optionally writing to a log file.

## SYNTAX

```
Write-LogMessage [[-Message] <String>] [[-Level] <String>] [[-OutputFileName] <String>] [[-Facility] <Int32>]
 [[-Tag] <String>] [[-ObjectOutFile] <String>] [[-ObjectFormat] <String>] [-PassThru]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function logs messages with a timestamp and a specified log level.
It can output to the console and optionally write to a log file.
The log message can also be saved as an object in either CSV or JSON Lines format.

## EXAMPLES

### EXAMPLE 1
```
# Logs a message with INFO level to the console and the default log file.
Write-LogMessage -Message "This is a test message" -Level "INFO"
```

### EXAMPLE 2
```
# Logs an update message and saves the log message object in JSON Lines format to the specified file
Write-LogMessage -Message "Update completed" -Level "UPDATE" -ObjectOutFile "C:\Logs\update.jsonl" -ObjectFormat "JsonLines"
```

## PARAMETERS

### -Facility
Syslog facility number (Defaults to 13, which is a log audit message).

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
Default value: 13
Accept pipeline input: False
Accept wildcard characters: False
```

### -Level
The log level (INFO, WARNING, ERROR, etc.).
Default is INFO.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: INFO
Accept pipeline input: False
Accept wildcard characters: False
```

### -Message
The actual log message describing the event

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -ObjectFormat
Format for the log message object output.
Can be 'Csv' or 'JsonLines'.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 7
Default value: JsonLines
Accept pipeline input: False
Accept wildcard characters: False
```

### -ObjectOutFile
Optional full path to a file where the log message object will be saved.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -OutputFileName
Optional full path to a log file where the message will be saved.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 3
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PassThru
If specified, the function will return the log message object instead of just writing to the console

```yaml
Type: System.Management.Automation.SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -ProgressAction
{{ Fill ProgressAction Description }}

```yaml
Type: System.Management.Automation.ActionPreference
Parameter Sets: (All)
Aliases: proga

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Tag
This is the name of the application being logged (default is 'Powershell').

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: Powershell
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES
Author:         Soeren Kahr
Version:        1.9
Created:        2025-05-24
Last Modified:  2025-10-05

## RELATED LINKS
