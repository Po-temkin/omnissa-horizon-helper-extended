# Omnissa.Horizon.Helper.Extended

Additional advanced functions for the Omnissa Horizon View API.
Extends [Omnissa.Horizon.Helper](https://developer.omnissa.com/horizon-powercli/) - it does **not** include or modify it.

## Requirements

- `Omnissa.VimAutomation.HorizonView`
- `Omnissa.Horizon.Helper` (download from [Omnissa Developer](https://developer.omnissa.com/horizon-powercli/))

## Installation

Copy the `Omnissa.Horizon.Helper.Extended` folder to a path in `$env:PSModulePath`, then:

```powershell
Import-Module Omnissa.Horizon.Helper.Extended   # imports required modules first
Connect-HVServer -Server <connection server>
Get-Command -Module Omnissa.Horizon.Helper.Extended
```

## Functions

| Area | Functions |
|---|---|
| Objects / permissions | Get-HVADDomainInfo, Get-HVUserOrGroupSummary, Get-HVRoleInfo, Get-HVAccessGroupInfo, New-HVPermisson |
| Desktop pools | Get-HVMachineToPushImage, Set-HVPoolGIVM |
| Sessions | Send-HVSessionMessage, Disconnect-HVSession |
| Event database / logging | Set-HVEventDatabase, Set-HVEventSettings, Set-HVFileLog |
| vCenter Server | New-HVvCenterServer, Remove-HVvCenterServer |
| Domain accounts | New-HVDomainAccount, Remove-HVDomainAccount |
| Global settings / policies | Set-HVGlobalSettingsGeneral, Set-HVGlobalPolicies |
| Other | Set-HVCEIP |

Use `Get-Help <function> -Full` for details.

## Overrides

- **Set-HVEventDatabase** replaces the cmdlet of the same name from `Omnissa.Horizon.Helper`
  (this module is imported after it). If you re-import `Omnissa.Horizon.Helper` with `-Force`,
  the original takes precedence again. Call a specific one with a module-qualified name:
  `Omnissa.Horizon.Helper.Extended\Set-HVEventDatabase`.
- **Get-MapEntry** (private) accepts `$null` for `-Value`. It affects only this module's functions.

## Patching the original module (recommended)

This module was developed and tested with `Omnissa.Horizon.Helper` patched by
`Patch-HVHelperGetMapEntry.ps1` (project root). Apply the patch to get the behaviour
the module was designed for. Keep an untouched copy of the original module as a backup.

The patch replaces the private `Get-MapEntry` inside `Omnissa.Horizon.Helper` so its cmdlets
(`Set-HVPool`, `Set-HVFarm`, `Set-HVMachine`, `Set-HVGlobalEntitlement`, `Set-HVGlobalSettings`)
accept `-Value $null` / `null` in JSON specs, i.e. can clear a property.
It is session-only (re-apply after a new session or `Import-Module -Force`) and relies on module internals.

```powershell
.\Patch-HVHelperGetMapEntry.ps1 -ModulePath 'D:\Modules\Omnissa.Horizon.Helper'          # apply
.\Patch-HVHelperGetMapEntry.ps1 -ModulePath 'D:\Modules\Omnissa.Horizon.Helper' -Revert  # revert
```

## Example Scripts

Usage examples are in the `Example Scripts` folder.

## Tested against

- Horizon Connection Server 8.8
- PowerShell 5.1
