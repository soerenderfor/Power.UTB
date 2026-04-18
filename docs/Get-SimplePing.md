---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-SimplePing

## SYNOPSIS
Tests if one or more hosts are reachable via ICMP ping.

## SYNTAX

```
Get-SimplePing [-InputObject] <String> [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function checks reachability of one or more hosts using the Test-Connection cmdlet.
It supports pipeline input and returns an object with the host and its reachability status.

## EXAMPLES

### EXAMPLE 1
```
Get-SimplePing -InputObject "host.domain.com"
```

### EXAMPLE 2
```
"host1", "host2" | Get-SimplePing
```

## PARAMETERS

### -InputObject
One or more hostnames or IP addresses to test.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: True (ByValue)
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
Author:         Soeren Kahr
Version:        1.6
Created:        2024-06-30
Last Modified:  2025-08-11

## RELATED LINKS
