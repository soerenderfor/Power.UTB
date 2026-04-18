---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# GetMachines

## SYNOPSIS
Retrieves information about all machines in the VMware Horizon environment.

## SYNTAX

```
GetMachines [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Queries Horizon View API for MachineNamesView via QueryService service.

## EXAMPLES

### EXAMPLE 1
```
# Call the function and store the result
$machines = GetMachines
```

### EXAMPLE 2
```
# Filters the machines by username.
$machines | Where-Object { $_.Machine -like '*user3*' }
```

### EXAMPLE 3
```
# Filters the machines by pool.
$machines | Where-Object { $_.Pool -eq 'dt-pool-persistent' }
```

### EXAMPLE 4
```
# Filters the machines by OS.
$machines | Where-Object { $_.OS -like '*Windows 10*' }
```

### EXAMPLE 5
```
# Filters the machines by status.
$machines | Where-Object { $_.Status -eq 'CONNECTED' }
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
