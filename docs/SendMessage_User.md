---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# SendMessage_User

## SYNOPSIS
Sends a warning message to a user session in VMware Horizon.

## SYNTAX

```
SendMessage_User [[-HvServer] <Object>] [-SessionId] <SessionId> [[-UserName] <String>] [[-VDIName] <String>]
 [[-Severity] <String>] [[-Message] <String>] [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function sends a warning message to a specified user session in VMware Horizon using the View API services.
It allows customization of the message severity and content.

## EXAMPLES

### EXAMPLE 1
```
# Send a warning message to a user session
SendMessage_User -SessionId $sessionid -UserName $username -VDIName $vdiname -Severity $severity -Message $message
```

### EXAMPLE 2
```
# Send a warning message to a user session using pipeline input
$session | SendMessage_User -UserName $username -VDIName $vdiname -Severity $severity -Message $message
```

## PARAMETERS

### -HvServer
The Horizon server connection object.
If not provided, the function will attempt to retrieve it.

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

### -Message
The content of the message to be sent to the user.
This parameter is optional and can be up to 500 characters long.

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
The ID of the user session to be logged off.
This parameter is mandatory and must not be null or empty.

```yaml
Type: VMware.Hv.SessionId
Parameter Sets: (All)
Aliases: Id

Required: True
Position: 2
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -Severity
The severity level of the message.
Valid values are 'INFO', 'WARNING', and 'ERROR'.
The default is 'ERROR'.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 5
Default value: WARNING
Accept pipeline input: False
Accept wildcard characters: False
```

### -UserName
The username of the user to be logged off.
This parameter is optional and can be used for logging purposes.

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

### -VDIName
The name of the VDI associated with the user session.
This parameter is optional and can be used for logging purposes.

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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### A string indicating the result of the operation:
### 'Warned' if the message was sent successfully, or 'Detected' if there was an error.
## NOTES
Author:         Soeren Kahr
Version:        1.2.1
Created:        2025-09-25
Last Modified:  2025-11-15

## RELATED LINKS
