---
external help file: Power.UTB-help.xml
Module Name: Power.UTB
online version:
schema: 2.0.0
---

# Get-StoredCredential

## SYNOPSIS
Retrieves or creates stored credentials securely using .clixml files.

## SYNTAX

```
Get-StoredCredential [-CredentialDirectory] <String> [[-CredentialName] <String>] [-ForceNew]
 [-ProgressAction <ActionPreference>] [<CommonParameters>]
```

## DESCRIPTION
This function manages credentials used for authentication with systems such as ESXi, vCenter, HCX, or Horizon.
If a credential file exists in the specified directory, it is imported.
If not-or if importing fails-the function prompts the user for credentials
and stores them securely in a .clixml file for future use.
This ensures consistent and secure automation without storing plain-text passwords.

Optionally, the -ForceNew switch allows users to prompt for fresh credentials and overwrite the existing file.

## EXAMPLES

### EXAMPLE 1
```
# Loads the credentials from C:\Scripts\Creds\vCenter.clixml or prompts to create them if not present.
Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -CredentialName "vCenter"
```

### EXAMPLE 2
```
# Prompts for new credentials and overwrites the existing ConnectCreds.clixml file.
Get-StoredCredential -CredentialDirectory "C:\Scripts\Creds" -ForceNew
```

## PARAMETERS

### -CredentialDirectory
The full path to the directory where the credential file is stored or should be created.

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

### -CredentialName
The name of the credential file (without the .clixml extension).
Default is 'ConnectCreds'.

```yaml
Type: System.String
Parameter Sets: (All)
Aliases:

Required: False
Position: 2
Default value: ConnectCreds
Accept pipeline input: False
Accept wildcard characters: False
```

### -ForceNew
Forces a new credential prompt and overwrites the existing file if it exists.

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

### CommonParameters
This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutVariable, -OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](http://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES
Author:         Soeren Kahr
Version:        1.6
Created:        2024-11-06
Last Modified:  2025-10-05

## RELATED LINKS
