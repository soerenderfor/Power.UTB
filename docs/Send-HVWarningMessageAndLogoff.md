---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Send-HVWarningMessageAndLogoff

## SYNOPSIS
Send a warning message to Horizon sessions and log them off, with optional VDI deletion and restart.

## SYNTAX

### ByObject (Default)
```
Send-HVWarningMessageAndLogoff [-HvServer <Object>] -InputObject <Object[]> [-UserName <String>]
 [-VDIName <String>] [-ServiceMessage_Warning <String>] [-WarnDelaySeconds <Int32>]
 [-RetryDelaySeconds <Int32>] [-UseForcedLogoff <Boolean>] [-DeleteVDIOnFail <Boolean>]
 [-DeleteFromDisk <Boolean>] [-PassThru] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

### ById
```
Send-HVWarningMessageAndLogoff [-HvServer <Object>] -SessionId <Object> -SessionIds <Object[]>
 [-UserName <String>] [-VDIName <String>] [-ServiceMessage_Warning <String>] [-WarnDelaySeconds <Int32>]
 [-RetryDelaySeconds <Int32>] [-UseForcedLogoff <Boolean>] [-DeleteVDIOnFail <Boolean>]
 [-DeleteFromDisk <Boolean>] [-PassThru] [-ProgressAction <ActionPreference>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## DESCRIPTION
This cmdlet sends a warning message to specified Horizon sessions, waits for a defined period,
attempts to log them off, and if that fails, optionally deletes the associated VDI and restarts the session.
It supports input by session ID or by passing session objects, and includes parameters for customizing the
warning message, delays, and behavior on failure.

## EXAMPLES

### EXAMPLE 1
```
# Sends a warning message to the session with ID 'session-12345'
# waits 60 seconds, attempts a forced logoff, and returns detailed results.
```

Send-HVWarningMessageAndLogoff -SessionId 'session-12345' -WarnDelaySeconds 60 -UseForcedLogoff -PassThru

### EXAMPLE 2
```
# Retrieves all sessions for user 'jdoe', sends a warning message, waits 30 seconds, attempts logoff,
# deletes the VDI on failure, and returns detailed results.
```

Get-HVSessionList | Where-Object { $_.Base.UserName -eq 'jdoe' } |
Send-HVWarningMessageAndLogoff -WarnDelaySeconds 30 -DeleteVDIOnFail -PassThru

### EXAMPLE 3
```
# Sends a warning message to all sessions idle for more than 120 minutes, waits 30 seconds, attempts logoff,
# deletes the VDI on failure, and returns detailed results.
```

Get-HVSessionList | Where-Object { $_.SessionData.IdleDuration -gt 120 } |
Send-HVWarningMessageAndLogoff -WarnDelaySeconds 30 -DeleteVDIOnFail -PassThru

### EXAMPLE 4
```
# Sends a warning message to all sessions in $sessions, waits 120 seconds, then attempts
# to log off each session. If logoff fails, attempts to delete the VDI and finally restarts the session.
```

$sessions | Send-HVWarningMessageAndLogoff -WarnDelaySeconds 120 -PassThru

## PARAMETERS

### -DeleteFromDisk
Will delete the VDI from the datastore.
Required for Instant Clone / Linked Clone VMs.
Default is $true.

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: True
Accept pipeline input: False
Accept wildcard characters: False
```

### -DeleteVDIOnFail
If $true and logoff fails, attempt to delete the associated VDI.
Default is $true.

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: True
Accept pipeline input: False
Accept wildcard characters: False
```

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
Array of session ID objects to target.
This parameter is part of the 'ByObject' parameter set.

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

### -PassThru
If set, returns detailed results per session processed
PSCustomObject with SessionId, UserName, VDIName, Action, Status, Message/Error, Timestamp.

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

### -RetryDelaySeconds
Wait before retrying actions such as VDI deletion or session restart.
Default is 15 seconds.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: 15
Accept pipeline input: False
Accept wildcard characters: False
```

### -ServiceMessage_Warning
The warning message to send before logoff session(s).
Default polite warning.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases: Message

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -SessionId
Single session ID to target.
This parameter is part of the 'ById' parameter set.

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
Array of session IDs to target.
This parameter is part of the 'ById' parameter set.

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

### -UseForcedLogoff
If $true, uses Session_LogoffSessionsForced else Session_LogoffSessions.
Default is $false.

```yaml
Type: System.Boolean
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -UserName
Optional username to associate with the session(s).
Used for context/logging if not derivable from InputObject.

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
Optional VDI DNS/name to associate with the session(s).
Used for context/logging if not derivable from InputObject.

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

### -WarnDelaySeconds
Wait after sending the warning message before attempting to log off the session(s).
Default is 120 seconds.

```yaml
Type: System.Int32
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: 120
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
Version:        2.1.5
Created:        2025-06-23
Last Modified:  2025-10-05

## RELATED LINKS
