<#
.SYNOPSIS
  Monkey patch: replaces the private Get-MapEntry inside Omnissa.Horizon.Helper
  with a version that accepts $null for -Value.

.DESCRIPTION
  The original private Get-MapEntry has a mandatory -Value without [AllowNull()],
  so the original cmdlets cannot clear a property:

    Set-HVPool -PoolName 'Pool01' -Key 'some.property' -Value $null   # fails
    Set-HVPool -PoolName 'Pool01' -Spec .\spec.json                   # fails if spec has "some.property": null

  Affected: Set-HVPool, Set-HVFarm, Set-HVMachine, Set-HVGlobalEntitlement, Set-HVGlobalSettings.

  The function is redefined in the original module's own scope, so its cmdlets pick it up.
  Exporting Get-MapEntry from another module would NOT work: the module's private
  function is always found first.

  The patch lives only in the current session and is lost on
  'Import-Module Omnissa.Horizon.Helper -Force' or a new session.
  It relies on module internals (the private function name) - re-check after updating
  Omnissa.Horizon.Helper.

.PARAMETER ModulePath
  Path to Omnissa.Horizon.Helper (.psd1, .psm1 or module folder) to patch. Required.
  If that copy is already loaded, the loaded instance is patched.

.PARAMETER Revert
  Restores the original Get-MapEntry saved by a previous run in this session.

.EXAMPLE
  . '.\Patch-HVHelperGetMapEntry.ps1' -ModulePath 'D:\Modules\Omnissa.Horizon.Helper'

.EXAMPLE
  . '.\Patch-HVHelperGetMapEntry.ps1' -ModulePath 'D:\Modules\Omnissa.Horizon.Helper' -Revert

.NOTES
  Author  : Roman Kovalev
  Example script, not part of Omnissa.Horizon.Helper.Extended. Use at your own risk.
#>

[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$ModulePath,

  [switch]$Revert
)

# Quotes are kept literally when the path is typed at the mandatory-parameter prompt
$ModulePath = $ModulePath.Trim().Trim('"', "'")
if (-not (Test-Path -LiteralPath $ModulePath)) {
  throw "Module path not found: '$ModulePath'"
}

# Returns the already loaded copy if this path is loaded, otherwise loads it
$imported = @(Import-Module -Name $ModulePath -PassThru -DisableNameChecking -ErrorAction Stop)

# A .psd1 without RootModule is a Manifest module; the functions live in its nested .psm1.
# Patch the first Script module: either the imported one itself or its nested .psm1.
$module = @($imported + $imported.NestedModules) |
  Where-Object { $_.ModuleType -eq 'Script' } | Select-Object -First 1

if (-not $module) {
  throw "No script module found at '$ModulePath'."
}
Write-Host "Target module: $($module.Path)"

$current = & $module { Get-Command -Name 'Get-MapEntry' -CommandType Function -ErrorAction SilentlyContinue }
if (-not $current) {
  throw "Private function Get-MapEntry not found in $($module.Path). Module internals may have changed."
}

if ($Revert) {
  $original = & $module { $script:__OriginalGetMapEntry }
  if (-not $original) {
    Write-Warning 'Nothing to revert: patch was not applied in this session.'
    return
  }
  & $module {
    Set-Item -Path 'function:script:Get-MapEntry' -Value $script:__OriginalGetMapEntry
    Remove-Variable -Name '__OriginalGetMapEntry' -Scope Script
  }
  Write-Host 'Get-MapEntry restored to original.' -ForegroundColor Green
  return
}

if (& $module { $script:__OriginalGetMapEntry }) {
  Write-Warning 'Get-MapEntry is already patched in this session. Nothing to do.'
  return
}

& $module {
  # Keep the original to allow -Revert
  $script:__OriginalGetMapEntry = ${function:Get-MapEntry}

  function script:Get-MapEntry {
    param(
      [Parameter(Mandatory = $true)]
      $Key,

      [Parameter(Mandatory = $true)]
      [AllowNull()]
      $Value
    )

    $update = New-Object Omnissa.Horizon.MapEntry
    $update.key = $Key
    $update.value = $Value
    return $update
  }
}

Write-Host 'Get-MapEntry patched: -Value now accepts $null.' -ForegroundColor Green
