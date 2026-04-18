---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-VMInformation

## SYNOPSIS
Get detailed information from one or more VM objects.

## SYNTAX

### Pipeline (Default)
```
Get-VMInformation [-InputObject <PSObject[]>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

### NonPipeline
```
Get-VMInformation [[-Name] <String[]>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Retrieves VM metadata including host, cluster, vCenter, datastores, network, IP, and VMware Tools state.
Supports both pipeline input and -Name parameter.

## EXAMPLES

### EXAMPLE 1
```
Get-VM -Name VM1, VM2 | Get-VMInformation
```

### EXAMPLE 2
```
Get-VMInformation -Name VM1, VM2
```

## PARAMETERS

### -InputObject
One or more VM objects piped into the function.

```yaml
Type: System.Management.Automation.PSObject[]
Parameter Sets: Pipeline
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: True (ByValue)
Accept wildcard characters: False
```

### -Name
Name(s) of VM(s) to retrieve information for (non-pipeline).

```yaml
Type: System.String[]
Parameter Sets: NonPipeline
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

## NOTES
This function is forked and adapted from the original Get-VMInfo function by Luc Dekens

This version has been modified to fit into the Power.UTB module.

Author:         Soeren Kahr
Version:        1.7 (adapted from original by Luc Dekens)
Created:        2024-11-09
Last Modified:  2025-10-05

## RELATED LINKS
