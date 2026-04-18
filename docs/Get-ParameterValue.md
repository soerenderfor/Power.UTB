---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-ParameterValue

## SYNOPSIS
Helper function - Find-HVMachine

Returns the first non-null, non-empty value for any of the given keys in a hashtable.

## SYNTAX

```
Get-ParameterValue [-Hash] <IDictionary> [-Keys] <String[]> [[-Default] <Object>]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
Iterates the provided Keys (in order) and returns the first value found in Hash that is not:
    - $null
    - an empty/whitespace-only string
    - an empty collection (Count -eq 0)
Hashtable key lookup in PowerShell is case-insensitive by default.

## EXAMPLES

### Example 1
```powershell
PS C:\> {{ Add example code here }}
```

{{ Add example description here }}

## PARAMETERS

### -Default
Optional default value to return when nothing matches (otherwise returns $null).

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

### -Hash
The hashtable (or IDictionary) to search.

```yaml
Type: System.Collections.IDictionary
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Keys
Keys to test in order; the first usable value is returned.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: True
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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Object
## NOTES
Author:   Soeren Kahr
Version:  1.0
Created:  2025-08-18
Updated:  2025-08-18

## RELATED LINKS
