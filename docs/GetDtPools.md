---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# GetDtPools

## SYNOPSIS
Retrieves information about all Horizon View Desktop Pools.

## SYNTAX

```
GetDtPools [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Queries Horizon View API for DesktopSummaryView via QueryService service.

## EXAMPLES

### EXAMPLE 1
```
# Call the function and store the result
$dtpools = GetDtPools
```

### EXAMPLE 2
```
# Filters the pools by name.
$dtpools | Where-Object { $_.'Pool Name' -eq 'TestPool1' }
```

### EXAMPLE 3
```
# Filters the pools by enabled status.
$dtpools | Where-Object { $_.Enabled -eq $true }
```

### EXAMPLE 4
```
# Filters the pools by number of sessions.
$dtpools | Where-Object { $_.Sessions -gt 0 }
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

### System.Collections.Generic.List[PSCustomObject]
## NOTES
Author:         Soeren Kahr
Version:        1.2
Created:        2025-08-30
Last Modified:  2025-09-12

## RELATED LINKS
