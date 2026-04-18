---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Find-HVPool

## SYNOPSIS
Finds Horizon desktop pools (DesktopSummaryView) using the View API.

## SYNTAX

```
Find-HVPool [[-HvServer] <Object>] [[-Name] <String[]>] [[-DisplayName] <String[]>] [[-Enabled] <Boolean>]
 [[-PoolType] <String>] [[-UserAssignment] <String>] [[-ProvisioningEnabled] <Boolean>] [[-MaxCount] <Int32>]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function builds a QueryDefinition against the Horizon View API entity
\`DesktopSummaryView\` and applies optional filters such as pool name,
display name, type, user assignment, enabled/provisioning state.
It supports wildcards (*, ?) on name/displayName, with server-side LIKE filters
when available, or client-side -like fallback when not supported.

Results are retrieved in pages via QueryService and concatenated into a
System.Collections.Generic.List\[object\].
This ensures predictable output
and avoids PowerShell array performance issues.

## EXAMPLES

### EXAMPLE 1
```
# Find all automated floating pools
Find-HVPool -PoolType AUTOMATED -UserAssignment FLOATING
```

### EXAMPLE 2
```
# Find all pools whose display name starts with "Win10"
Find-HVPool -DisplayName 'Win10*'
```

## PARAMETERS

### -DisplayName
Pool display name(s) (desktopSummaryData.displayName).
Supports multiple
values and wildcards.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 3
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Enabled
Boolean flag to filter pools by enablement state (base.enabled).
Nullable so the filter can be omitted.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -HvServer
Horizon View API connection object (from Connect-HVServer).
If omitted, defaults to the first element of global:DefaultHVServers.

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

### -MaxCount
Optional early-exit limit.
Stops returning results after this number
of matches.
Set to 0 (default) for no limit.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: 8
Default value: 0
Accept pipeline input: False
Accept wildcard characters: False
```

### -Name
Pool system name(s) (base.name).
Supports multiple values and wildcards.

```yaml
Type: System.String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PoolType
Pool type: MANUAL, AUTOMATED, RDS.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: AUTOMATED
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

### -ProvisioningEnabled
Boolean flag to filter pools by provisioning state
(desktopSummaryData.provisioningEnabled).
Nullable so the filter can be omitted.

```yaml
Type: System.Nullable`1[System.Boolean]
Parameter Sets: (All)
Aliases:

Required: False
Position: 7
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -UserAssignment
User assignment: FLOATING or DEDICATED.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 6
Default value: FLOATING
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Collections.Generic.List[object]
### Each object is a DesktopSummaryView returned from the Horizon View API.
## NOTES
- Uses QueryService_Create / QueryService_GetNext with safe cleanup.
- Falls back to client-side wildcard matching when LIKE is unsupported.
- Always returns a .NET List (may be empty), never $null.

Author:         Soeren Kahr
Version:        2.2
Created:        2025-08-20
Last Modified:  2025-09-01

## RELATED LINKS
