---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-HVMachineSummary

## SYNOPSIS
Query Horizon machines by pool, name, DNS, or state and return concise summaries.

## SYNTAX

```
Get-HVMachineSummary [[-HvServer] <Object>] [[-PoolName] <String>] [[-MachineName] <String>]
 [[-DnsName] <String>] [[-State] <String>] [[-JsonFilePath] <String>] [[-SuppressInfo] <Boolean>]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Wraps Find-HVMachine (MachineNamesView) with simple guardrails:
    - Requires at least one filter (PoolName/MachineName/DnsName/State) to avoid "return everything".
    - Uses named parameters to call Find-HVMachine.
    - Emits verbose diagnostics (no Write-Host).
    - Optionally writes the result to JSON.
Returns an array (may be empty).
Never $null.

## EXAMPLES

### EXAMPLE 1
```
Get-HVMachineSummary -PoolName 'WIN10POOL' -State CONNECTED -Verbose
```

### EXAMPLE 2
```
Get-HVMachineSummary -DnsName 'w10-*' -JsonFilePath 'out\machines.json'
```

## PARAMETERS

### -DnsName
DNS/FQDN to filter on.
Wildcards supported by Find-HVMachine.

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
Horizon API connection from Connect-HVServer.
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

### -JsonFilePath
Optional path to write the result as UTF-8 JSON.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -MachineName
Machine display name to filter on.
Wildcards supported by Find-HVMachine.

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
Desktop pool system name to filter on.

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
Basic state to filter on (e.g.
AVAILABLE, CONNECTED, ERROR, ...).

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

### -SuppressInfo
If set, suppress warning when no machines are found.

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: 7
Default value: True
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### object[]   (MachineNamesView[])
## NOTES
Author:         Soeren Kahr
Version:        2.1
Created:        2025-08-22
Last Modified:  2025-09-18

## RELATED LINKS
