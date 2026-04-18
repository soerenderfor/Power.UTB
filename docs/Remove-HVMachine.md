---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Remove-HVMachine

## SYNOPSIS
Removes one or more Horizon desktops by name, with optional delete-from-disk.

## SYNTAX

```
Remove-HVMachine [-MachineNames] <String[]> [[-DeleteFromDisk] <Boolean>] [[-HvServer] <Object>]
 [[-ForceLogoff] <Boolean>] [[-MaxLogoffRetries] <Int32>] [[-RetryDelaySeconds] <Int32>]
 [[-ArchivePersistentDisk] <Boolean>] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## DESCRIPTION
Finds machines via QueryService (MachineNamesView), optionally forces session logoff with
retries, and removes them using Machine_DeleteMachines.
Supports -WhatIf/-Confirm and
returns a list of result objects (Machine, Action, Status, Message).
Null-safe throughout.

## EXAMPLES

### EXAMPLE 1
```
Remove-HVMachine -MachineNames 'LAX-WIN10-002','LAX-WIN10-003'
```

### EXAMPLE 2
```
Remove-HVMachine -MachineNames 'ManualVM01' -DeleteFromDisk:$false -WhatIf
```

## PARAMETERS

### -ArchivePersistentDisk
Set to $true to archive persistent disks (if applicable).
Default: $false.

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: 7
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -DeleteFromDisk
When $true, also deletes underlying VM in vCenter (required for IC/LC).
Default: $true.
When $false, only removes from Horizon inventory (valid for full clones).

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: True
Accept pipeline input: False
Accept wildcard characters: False
```

### -ForceLogoff
If provided, controls whether to attempt forced logoff of active sessions before delete.
If omitted, defaults to $true (forced logoff attempted).

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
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
Position: 3
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -MachineNames
One or more Base.Name entries to remove.
Mandatory.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -MaxLogoffRetries
Max retry cycles while waiting for sessions to clear.
Default: 10.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: 10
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

### -RetryDelaySeconds
Delay between retries.
Default: 5.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: 5
Accept pipeline input: False
Accept wildcard characters: False
```

### -Confirm
Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
Parameter Sets: (All)
Aliases: cf

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -WhatIf
Shows what would happen if the cmdlet runs.
The cmdlet is not run.

```yaml
Type: System.Management.Automation.SwitchParameter
Parameter Sets: (All)
Aliases: wi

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

### System.Collections.Generic.List[psobject]
### (Machine, Action, Status, Message)
## NOTES
Author:         Soeren Kahr
Version:        1.6
Created:        2025-08-13
Last Modified:  2025-10-05

## RELATED LINKS
