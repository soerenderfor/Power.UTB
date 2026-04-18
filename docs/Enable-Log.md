---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Enable-Log

## SYNOPSIS
Initializes classic text log + default JSONL object log.
Removes old logs.

## SYNTAX

```
Enable-Log [[-RetentionDays] <Int32>] [[-LogRoot] <String>] [-ProgressAction <ActionPreference>]
 [<CommonParameters>]
```

## DESCRIPTION
Creates a 'Logs' folder in the same directory as the script.
The log file is named after the script name + date + time.
Deletes log files older than a configurable number of days.

## EXAMPLES

### EXAMPLE 1
```
# Initializes logging with a retention period of 14 days.
Enable-Log -RetentionDays 14
```

### EXAMPLE 2
```
# Initializes logging in the specified directory "C:\MyLogs" with a retention period of 30 days.
Enable-Log -LogRoot "C:\MyLogs" -RetentionDays 30
```

### EXAMPLE 3
```
# Initializes logging in the specified directory "C:\Logs".
Enable-Log -LogRoot "C:\Logs"
```

## PARAMETERS

### -LogRoot
Root folder for logs.
Default is the script's directory.
If specified, this will override the script's directory.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: None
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

### -RetentionDays
Days to keep logs (both .log and .jsonl).
Default 45.
Valid range is 1 to 1827 days (5 years).
If set to 0, logs will not be deleted.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 1
Default value: 45
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES
Author:         Soeren Kahr
Version:        1.3
Created:        2025-08-07
Last Modified:  2025-08-21

## RELATED LINKS
