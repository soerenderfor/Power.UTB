---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVPool

## SYNOPSIS
Gets full Horizon pool objects (DesktopInfo) by filters or from piped summaries.

## SYNTAX

```
Get-HVPool [[-HvServer] <Object>] [[-Name] <String[]>] [[-DisplayName] <String[]>] [[-PoolName] <String>]
 [[-PoolDisplayName] <String>] [[-Enabled] <Boolean>] [[-PoolType] <String>] [[-UserAssignment] <String>]
 [[-ProvisioningEnabled] <Boolean>] [[-MaxCount] <Int32>] [[-InputObject] <Object[]>]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
To fetch full pool details efficiently, this cmdlet either:
    - Resolves summaries via Find-HVPool using your filters, then batch-fetches DesktopInfo, or
    - Accepts pipeline input of objects that carry .Id (e.g., DesktopSummaryView) and fetches DesktopInfo.

Uses Desktop_GetInfos for batch performance and falls back to per-id on error.
Returns an empty array if nothing matches (never $null, never prompts).

## EXAMPLES

### EXAMPLE 1
```
# Filtered fetch
Get-HVPool -Name 'Win10*' -Enabled $true -UserAssignment FLOATING
```

### EXAMPLE 2
```
# From summaries
Get-HVPoolSummary -DisplayName 'W11*' | Get-HVPool
```

## PARAMETERS

### -DisplayName
Pool display name(s).
Supports wildcards og multiple values.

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
Omit to not filter.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -HvServer
Horizon View API connection (from Connect-HVServer).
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

### -InputObject
Pipeline input carrying .Id or .Base.Id (e.g., objects from Get-HVPoolSummary / Find-HVPool).

```yaml
Type: System.Object[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 11
Default value: None
Accept pipeline input: True (ByValue)
Accept wildcard characters: False
```

### -MaxCount
Early-exit limit when resolving summaries.
0 means no limit.
Default: 0.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 10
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

### -PoolDisplayName
Backward-compatible alias for -DisplayName (single value).

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PoolName
Backward-compatible alias for -Name (single value).

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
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
Position: 7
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
Filter on provisioning enabled (true/false).
Omit to not filter.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 9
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
Position: 8
Default value: FLOATING
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### object[]  (DesktopInfo[])
## NOTES
Author:   Soeren Kahr
Version:  2.4
Created:  2025-08-20
Updated:  2025-09-01

## RELATED LINKS
