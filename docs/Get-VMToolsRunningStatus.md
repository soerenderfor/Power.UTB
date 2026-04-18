---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-VMToolsRunningStatus

## SYNOPSIS
Checks if VMware Tools are continuously running for a minimum time on a VM.

## SYNTAX

```
Get-VMToolsRunningStatus [-vmView] <VirtualMachine> [[-TimeoutMinutes] <Int32>] [[-StableMinutes] <Int32>]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Waits until VMware Tools status is 'guestToolsRunning' continuously for at least 5 minutes.
Times out after a configurable timeout (default 10 minutes).

## EXAMPLES

### EXAMPLE 1
```
Get-VMToolsRunningStatus -vmView $vmView
```

## PARAMETERS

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

### -StableMinutes
How long VMware Tools must run continuously before success.
Default: 5 minutes.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 3
Default value: 5
Accept pipeline input: False
Accept wildcard characters: False
```

### -TimeoutMinutes
How long to wait in total before giving up.
Default: 10 minutes.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: 10
Accept pipeline input: False
Accept wildcard characters: False
```

### -vmView
The virtual machine view object to check.

```yaml
Type: VMware.Vim.VirtualMachine
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Boolean
## NOTES
Author:         Soeren Kahr
Version:        1.5
Created:        2024-06-30
Last Modified:  2025-07-31

## RELATED LINKS
