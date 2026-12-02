@{
  RootModule        = 'Omnissa.Horizon.Helper.Extended.psm1'
  ModuleVersion     = '1.0.0'
  GUID              = 'e7eadc98-8aa8-4cff-a0e3-3f5eea2473c6'
  Author            = 'Roman Kovalev'
  Copyright         = '(c) Roman Kovalev. All rights reserved.'
  Description       = 'Additional advanced functions for Omnissa Horizon View API. Extends Omnissa.Horizon.Helper.'

  # Load order matters: Omnissa.Horizon.Helper is imported first,
  # so Set-HVEventDatabase from this module takes precedence.
  RequiredModules   = @('Omnissa.VimAutomation.HorizonView', 'Omnissa.Horizon.Helper')

  FunctionsToExport = @(
    # Object related
    'Get-HVADDomainInfo', 'Get-HVUserOrGroupSummary', 'Get-HVRoleInfo', 'Get-HVAccessGroupInfo', 'New-HVPermisson',
    # Desktop Pool related
    'Get-HVMachineToPushImage', 'Set-HVPoolGIVM',
    # Session related
    'Send-HVSessionMessage', 'Disconnect-HVSession',
    # Event Database related
    'Set-HVEventDatabase', 'Set-HVEventSettings', 'Set-HVFileLog',
    # vCenter Server related
    'New-HVvCenterServer', 'Remove-HVvCenterServer',
    # Domain related
    'New-HVDomainAccount', 'Remove-HVDomainAccount',
    # Global Settings related
    'Set-HVGlobalSettingsGeneral',
    # Policies related
    'Set-HVGlobalPolicies',
    # Other
    'Set-HVCEIP'
  )
  CmdletsToExport   = @()
  VariablesToExport = @()
  AliasesToExport   = @()

  PrivateData = @{
    PSData = @{
      Tags = @('Omnissa', 'Horizon', 'VDI', 'ViewAPI', 'PowerCLI')
    }
  }
}
