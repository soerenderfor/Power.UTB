---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVMachineDetail

## SYNOPSIS
Get detailed information about virtual machines in a VMware Horizon environment.

## SYNTAX

```
Get-HVMachineDetail [[-HvServer] <Object>] [[-SortBy] <String>] [-Descending]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
The Get-HVMachineDetail cmdlet retrieves detailed information about VDIs in VMware Horizon environment.
It provides insights into machine names, user, pool, state, host, datastore, and creation times.
This cmdlet is useful for administrators who need to monitor and manage VDIs within VMware Horizon infrastructure.

## EXAMPLES

### EXAMPLE 1
```
# Retrieves detailed information about VDIs from the Horizon server, sorted by machine name in descending order.
Get-HVMachineDetail
```

## PARAMETERS

### -Descending
Switch to sort the results in descending order.
Default is ascending order.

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

### -HvServer
View API service object from Connect-HVServer.
If omitted, the global default is used.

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

### -SortBy
The property by which to sort the results.
Default is 'data.name'.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: Data.name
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
Version:        1.1
Created:        2025-09-21
Last Modified:  2025-10-05

## RELATED LINKS
