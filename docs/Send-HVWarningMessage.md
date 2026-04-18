---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Send-HVWarningMessage

## SYNOPSIS
Sends a warning to Horizon session(s).
No confirmation prompts unless -WhatIf or -Confirm is used.

## SYNTAX

### ByObject (Default)
```
Send-HVWarningMessage [-HvServer <Object>] -InputObject <Object[]> [-UserName <String>] [-VDIName <String>]
 [-Message <String>] [-Severity <String>] [-PassThru] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

### ById
```
Send-HVWarningMessage [-HvServer <Object>] -SessionId <Object> -SessionIds <Object[]> [-UserName <String>]
 [-VDIName <String>] [-Message <String>] [-Severity <String>] [-PassThru] [-ProgressAction <ActionPreference>]
 [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
- Sends a message (ERROR severity by default).
- Two parameter sets:
    - ByObject: -InputObject (pipeline), auto-extracts .Id and derives per-item User/VDI context
    - ById:     -SessionId / -SessionIds (with optional global UserName/VDIName)
- With -PassThru, returns one detailed object per processed session.

## EXAMPLES

### EXAMPLE 1
```
# Sends a warning message to the specified session ID with the default WARNING severity.
Send-HVWarningMessage -SessionId $sid -Message "Please log off soon"
```

### EXAMPLE 2
```
Get-HVSessionList | Where-Object { $_.SessionData.IdleDuration -gt 120 } |
    Send-HVWarningMessage -Message "Idle timeout reached" -Severity ERROR -PassThru
```

### EXAMPLE 3
```
# Sends an ERROR message to all sessions in $sessions and returns detailed output objects.
$sessions | Send-HVWarningMessage -Message "Idle timeout reached" -Severity ERROR -PassThru
```

## PARAMETERS

### -HvServer
View API service object of Connect-HVServer cmdlet.

```yaml
Type: System.Object
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -InputObject
--- ByObject set ---

```yaml
Type: System.Object[]
Parameter Sets: ByObject
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByValue)
Accept wildcard characters: False
```

### -Message
Message text to send.
Default polite warning.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -PassThru
If specified, returns detailed results per session processed
PSCustomObject: with SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

```yaml
Type: System.Management.Automation.SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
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

### -SessionId
Single session id.

```yaml
Type: System.Object
Parameter Sets: ById
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -SessionIds
One or more session ids.

```yaml
Type: System.Object[]
Parameter Sets: ById
Aliases: Id, Session

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -Severity
The severity level of the message.
Valid values: INFO, WARNING, ERROR.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: ERROR
Accept pipeline input: False
Accept wildcard characters: False
```

### -UserName
Username (for context/logging).

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -VDIName
VDI DNS/name (for context/logging and delete fallback).

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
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

### String (overall)
### PSCustomObject: When -PassThru is used, returns one or more detailed objects with
### SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.
## NOTES
Author:         Soeren Kahr
Version:        2.1.2
Created:        2025-06-23
Last Modified:  2025-10-05

## RELATED LINKS
