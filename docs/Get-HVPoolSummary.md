---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVPoolSummary

## SYNOPSIS
Returns Horizon pool summaries (DesktopSummaryView) using optional filters.

## SYNTAX

```
Get-HVPoolSummary [[-HvServer] <Object>] [[-Name] <String[]>] [[-DisplayName] <String[]>]
 [[-Enabled] <Boolean>] [[-PoolType] <String>] [[-UserAssignment] <String>] [[-ProvisioningEnabled] <Boolean>]
 [[-MaxCount] <Int32>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Thin wrapper over Find-HVPool that returns DesktopSummaryView objects.
Supports name/displayName wildcard matching, equality filters for enabled,
type, user assignment, provisioning state, and an early-exit MaxCount.

## EXAMPLES

### EXAMPLE 1
```
Get-HVPoolSummary -DisplayName 'Win10*' -Enabled $true
```

## PARAMETERS

### -DisplayName
Pool display name(s).
Supports wildcards and multiple values.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 3
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Enabled
Filter by pool enablement (true/false).
Nullable to omit filter.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -HvServer
Horizon View API connection object (from Connect-HVServer).
Optional.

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

### -MaxCount
Early-exit limit.
0 means no limit.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 8
Default value: 0
Accept pipeline input: False
Accept wildcard characters: False
```

### -Name
Pool system name(s).
Supports wildcards and multiple values.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PoolType
MANUAL | AUTOMATED | RDS.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: AUTOMATED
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

### -ProvisioningEnabled
Filter by provisioning enabled (true/false).
Nullable to omit filter.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 7
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -UserAssignment
FLOATING | DEDICATED.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: FLOATING
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Collections.Generic.List[object] (DesktopSummaryView)
## NOTES
Author:   Soeren Kahr
Version:  2.4
Created:  2025-08-20
Updated:  2025-09-01

## RELATED LINKS
