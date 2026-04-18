---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVMachine

## SYNOPSIS
Gets full Horizon MachineInfo objects by filters or from piped summaries.

## SYNTAX

```
Get-HVMachine [[-HvServer] <Object>] [[-PoolName] <String>] [[-MachineName] <String>] [[-DnsName] <String>]
 [[-State] <String>] [[-InputObject] <Object[]>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
To fetch full VM-details (MachineInfo) efficiently, this cmdlet either:
    - Resolves summaries via Find-HVMachine (MachineNamesView) using your filters, then batch-fetches MachineInfo, or
    - Accepts pipeline input of objects that carry .Id or .Base.Id (e.g., from Find-HVMachine / Get-HVMachineSummary)
    and fetches full MachineInfo for those Ids.

Uses Machine_GetInfos for batch performance and falls back to per-id on error.
Returns an empty array if nothing matches (never $null, never prompts).

## EXAMPLES

### EXAMPLE 1
```
# Filtered fetch
Get-HVMachine -PoolName 'WIN10POOL' -State CONNECTED
```

### EXAMPLE 2
```
# From summaries
Find-HVMachine -PoolName 'WIN10POOL' -DnsName 'w10-*' | Get-HVMachine
```

## PARAMETERS

### -DnsName
Machine DNS name(s).
Supports wildcards og multiple values.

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
Pipeline input carrying .Id or .Base.Id (e.g., objects from Get-HVMachineSummary / Find-HVMachine).

```yaml
Type: System.Object[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: None
Accept pipeline input: True (ByValue)
Accept wildcard characters: False
```

### -MachineName
Machine display name(s).
Supports wildcards og multiple values.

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

### -PoolName
Pool system name(s).
Supports wildcards and multiple values.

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

### -State
BasicState filter (e.g., CONNECTED, DISCONNECTED, etc.).
Omit to not filter.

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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### object[]  (MachineInfo[])
## NOTES
Author:         Soeren Kahr
Version:        2.3
Created:        2025-08-20
Last Modified:  2025-09-01

## RELATED LINKS
