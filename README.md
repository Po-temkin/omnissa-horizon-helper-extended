# Omnissa.Horizon.Helper.Extended

Additional advanced functions for the Omnissa Horizon View API.
Extends [Omnissa.Horizon.Helper](https://developer.omnissa.com/horizon-powercli/) - it does **not** include or modify it.

The functions were written by the author; the code was reviewed and validated with the help of AI.

## Requirements

- `Omnissa.VimAutomation.HorizonView`
- `Omnissa.Horizon.Helper` (download from [Omnissa Developer](https://developer.omnissa.com/horizon-powercli/))

## Overrides

- **Set-HVEventDatabase** replaces the cmdlet of the same name from `Omnissa.Horizon.Helper`
  (this module is imported after it). If you re-import `Omnissa.Horizon.Helper` with `-Force`,
  the original takes precedence again. Call a specific one with a module-qualified name:
  `Omnissa.Horizon.Helper.Extended\Set-HVEventDatabase`.
- **Get-MapEntry** (private) accepts `$null` for `-Value`. It affects only this module's functions.

## Usage

1. Download or clone the repository and put it anywhere.
2. Patch the original module (see below).
3. Run the example scripts from their folder. They load the extension by a relative path
   (`$PSScriptRoot\..\..\Omnissa.Horizon.Helper.Extended`), so no installation is needed.

Or install the module like any other: copy the `Omnissa.Horizon.Helper.Extended` folder to a path in
`$env:PSModulePath` and import it by name. In that case edit the `Import-Module` line in the example
scripts accordingly:

```powershell
Import-Module 'Omnissa.Horizon.Helper.Extended' -DisableNameChecking -Force
```

## Patching the original module (recommended)

I developed and tested this module with `Omnissa.Horizon.Helper` patched by
`Patch-HVHelperGetMapEntry.ps1` (project root). The original module does not allow `$null`
values in updates, which breaks some usages, e.g. clearing a property. Apply the patch if you
want it to work as I expected. Keep an untouched copy of the original module as a backup.

The patch replaces the private `Get-MapEntry` inside `Omnissa.Horizon.Helper` so its cmdlets
(`Set-HVPool`, `Set-HVFarm`, `Set-HVMachine`, `Set-HVGlobalEntitlement`, `Set-HVGlobalSettings`)
accept `-Value $null` / `null` in JSON specs, i.e. can clear a property.
It is session-only (re-apply after a new session or `Import-Module -Force`) and relies on module internals.

```powershell
.\Patch-HVHelperGetMapEntry.ps1 -ModulePath 'D:\Modules\Omnissa.Horizon.Helper'          # apply
.\Patch-HVHelperGetMapEntry.ps1 -ModulePath 'D:\Modules\Omnissa.Horizon.Helper' -Revert  # revert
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

## Example Scripts

Usage examples are in the `Example Scripts` folder.

## Tested against

- Horizon Connection Server 2212 (8.8) - 2609.1 (8.20)
- PowerShell 5.1
