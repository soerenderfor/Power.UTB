---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Find-HVMachine

## SYNOPSIS
Finds Horizon machines by pool, name, DNS name, and/or state with safe pagination.

## SYNTAX

### Named (Default)
```
Find-HVMachine [-HvServer <Object>] [-PoolName <String>] [-MachineName <String[]>] [-DnsName <String[]>]
 [-State <String[]>] [-MaxCount <Int32>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

### Legacy
```
Find-HVMachine -Param <Hashtable> [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Queries the Horizon View API (MachineNamesView) using QueryService.
- Exact matches use QueryFilterEquals.
- Wildcards (*, ?) attempt QueryFilterLike (server-side).
If LIKE is unsupported in the environment,
    the function falls back to client-side -like filtering after paging.
- You can pass multiple values for MachineName/DnsName/State; values are OR-combined within each field,
    and fields are AND-combined together.
- PoolName is resolved to a DesktopId via Get-HVPoolSummary (case-insensitive).
- Uses safe pagination and can early-exit with -MaxCount.

Returns a .NET List\[object\] of MachineNamesView rows.
Empty list if no matches.

## EXAMPLES

### EXAMPLE 1
```
# Find a single machine in pool "Accounting" with a wildcard name
Find-HVMachine -PoolName 'Accounting' -MachineName 'ACC-W10-*' -MaxCount 1
```

### EXAMPLE 2
```
# Find all machines by FQDN pattern and specific states
Find-HVMachine -DnsName @('eu-vdi-??.corp.local','lab-*-01.corp.local') -State @('ERROR','MAINTENANCE')
```

### EXAMPLE 3
```
# Legacy usage
Find-HVMachine -Param @{ PoolName = 'Finance'; MachineName = 'FIN-VDI-01'; MaxCount = 1 }
```

## PARAMETERS

### -DnsName
One or more patterns for Base.DnsName.
Exact matches use Equals; wildcards (*, ?) use LIKE or fallback client-side filtering.
Multiple values are OR-combined.

```yaml
Type: System.String[]
Parameter Sets: Named
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -HvServer
View API service object from Connect-HVServer.
If omitted, the global default is used.

```yaml
Type: System.Object
Parameter Sets: Named
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -MachineName
One or more patterns for Base.Name.
Exact matches use Equals; wildcards (*, ?) use LIKE or fallback client-side filtering.
Multiple values are OR-combined.

```yaml
Type: System.String[]
Parameter Sets: Named
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -MaxCount
Maximum number of results to return (early-exit).
Default 0 = no limit.

```yaml
Type: System.Int32
Parameter Sets: Named
Aliases:

Required: False
Position: Named
Default value: 0
Accept pipeline input: False
Accept wildcard characters: False
```

### -Param
Legacy hashtable input.
Keys supported: HvServer, PoolName, MachineName, DnsName, State, MaxCount.
Provided for backward compatibility with older scripts.

```yaml
Type: System.Collections.Hashtable
Parameter Sets: Legacy
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PoolName
Desktop pool name.
Will be resolved to DesktopId before filtering.

```yaml
Type: System.String
Parameter Sets: Named
Aliases:

Required: False
Position: Named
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
One or more exact values for Base.BasicState (e.g., AVAILABLE, MAINTENANCE, ERROR).
Multiple values are OR-combined.

```yaml
Type: System.String[]
Parameter Sets: Named
Aliases:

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
Author:   Soeren Kahr
Version:  2.1
Created:  2025-08-09
Updated:  2025-09-01

## RELATED LINKS
