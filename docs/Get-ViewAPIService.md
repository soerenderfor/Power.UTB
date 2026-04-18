---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-ViewAPIService

## SYNOPSIS
Retrieves the View API service (ExtensionData) from the Horizon server connection.

## SYNTAX

```
Get-ViewAPIService [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Returns the ExtensionData of a connected Horizon View server
either passed as a parameter or from the default global connection.

## EXAMPLES

### Example 1
```powershell
PS C:\> {{ Add example code here }}
```

{{ Add example description here }}

## PARAMETERS

### -HvServer
Optional.
A ViewServerImpl object representing a connected Horizon server.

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

### ViewAPI ExtensionData object, or $null if not connected or invalid.
## NOTES
Get-ViewAPIService function is orginally part of VMware.Hv.Helper module.

This version has been modified to fit into the Power.UTB module.

Aurhor:         Soeren Kahr
Version:        1.4 (modified version from VMware.Hv.Helper)
Created:        2025-06-08
Last Modified:  2025-10-05

## RELATED LINKS
