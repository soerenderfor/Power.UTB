---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVGlobalSessionList

## SYNOPSIS
Retrieves all global Horizon View user sessions from every pod in a CPA environment.

## SYNTAX

```
Get-HVGlobalSessionList [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function queries the Horizon GlobalSessionQueryService across all pods in a
Cloud Pod Architecture (CPA) deployment to collect information about all active
global sessions.
It handles pagination automatically and safely, ensuring that
null or empty results are processed without errors.
Results from all pods are
combined into a single .NET generic list for efficient processing.

If no sessions are active, an empty list is returned instead of $null.

## EXAMPLES

### EXAMPLE 1
```
$globalSessions = Get-HVGlobalSessionList
if ($globalSessions.Count -eq 0) { "No active global sessions." }
```

## PARAMETERS

### -HvServer
The View API service object from Connect-HVServer.
If not provided, the function attempts to use the global default.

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
### Returns a combined list of session objects from all pods.
## NOTES
Author:         Soeren Kahr
Version:        1.2
Created:        2025-06-11
Last Modified:  2025-09-01

## RELATED LINKS
