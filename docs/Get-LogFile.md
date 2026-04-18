---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-LogFile

## SYNOPSIS
Helper function - Write-LogMessage

Retrieves the global log file path.

## SYNTAX

```
Get-LogFile [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function returns the path of the global log file where log messages are written.

## EXAMPLES

### EXAMPLE 1
```
Get-LogFile
Retrieves the path of the global log file set by Enable-Log or Set-LogFile.
```

## PARAMETERS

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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES
Author:         Soeren Kahr
Version:        1.0
Created:        2025-08-12
Last Modified:  2025-08-21

## RELATED LINKS
