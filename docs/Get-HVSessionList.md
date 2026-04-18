---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVSessionList

## SYNOPSIS
Retrieves all active Horizon View user sessions.

## SYNTAX

```
Get-HVSessionList [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Queries Horizon View API for SessionLocalSummaryView via QueryService.
Returns a .NET List\[object\].
If no sessions are found, an empty list is returned.
Always deletes the query to avoid leaks.

## EXAMPLES

### EXAMPLE 1
```
$sessions = Get-HVSessionList
if ($sessions.Count -eq 0) { "No sessions found" }
```

## PARAMETERS

### -HvServer
View API service object of Connect-HVServer cmdlet.

```yaml
Type: System.Object
Parameter Sets: (All)
Aliases:

Required: False
Position: 1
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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Collections.Generic.List[object]
## NOTES
Author:         Soeren Kahr
Version:        1.4
Created:        2025-08-12
Last Modified:  2025-09-01

## RELATED LINKS
