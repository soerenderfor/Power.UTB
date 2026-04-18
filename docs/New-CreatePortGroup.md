---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# New-CreatePortGroup

## SYNOPSIS
Creates a new port group on a virtual switch on an ESXi host.

## SYNTAX

```
New-CreatePortGroup [-CheckedHost] <String> [-NewPG] <String> [-NewPGVLAN] <Int32> [-VSwitchName] <String>
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Uses VMware PowerCLI to create a new port group with a specified VLAN ID on a selected virtual switch for a given ESXi host.

## EXAMPLES

### EXAMPLE 1
```
New-CreatePortGroup -CheckedHost "esxi01.domain.com" -NewPG "NewPortGroup" -NewPGVLAN 100 -VSwitchName "vSwitch0"
```

## PARAMETERS

### -CheckedHost
The ESXi host on which the new port group should be created.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -NewPG
The name of the new port group.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: True
Position: 2
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -NewPGVLAN
The VLAN ID to assign to the new port group (1-4094).

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: True
Position: 3
Default value: 0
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

### -VSwitchName
The virtual switch on the host where the port group should be created.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: True
Position: 4
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES
Author:         Soeren Kahr
Version:        1.6
Created:        2024-06-30
Last Modified:  2025-08-31

## RELATED LINKS
