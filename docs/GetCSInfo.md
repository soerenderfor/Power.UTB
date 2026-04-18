---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# GetCSInfo

## SYNOPSIS
Retrieves information about all Horizon View Connection Servers.

## SYNTAX

```
GetCSInfo [[-HvServer] <Object>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Queries Horizon View API for ConnectionServerHealth via ConnectionServerHealth service.

## EXAMPLES

### EXAMPLE 1
```
# # Call the function and store the result
$csinfo = GetCSInfo
```

### EXAMPLE 2
```
# Filters the connection servers by name.
$csinfo | Where-Object { $_.'Connection Server' -eq 'cs1.domain.local' }
```

### EXAMPLE 3
```
# Filters the connection servers by status.
$csinfo | Where-Object { $_.Status -ne 'OK' }
```

### EXAMPLE 4
```
# Filters the connection servers by version.
$csinfo | Where-Object { $_.Version -lt '8' }
```

### EXAMPLE 5
```
# Filters the connection servers by certificate health.
$csinfo | Where-Object { -not $_.'Certificate Health' }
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
