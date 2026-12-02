#Script Module : Omnissa.Horizon.Helper.Extended
#Author        : Roman Kovalev (Po-temkin)
#
#Additional advanced functions for Omnissa Horizon View API.
#Dependencies: Omnissa.VimAutomation.HorizonView, Omnissa.Horizon.Helper (see RequiredModules in .psd1)
#
#Overrides on import (this module is loaded after Omnissa.Horizon.Helper):
#  Set-HVEventDatabase - replaces the cmdlet of the same name from Omnissa.Horizon.Helper
#  Get-MapEntry        - private, with [AllowNull()] on -Value; affects this module only

#region Private helpers

function Get-ViewAPIService {
  <#
  .SYNOPSIS
    Returns the View API services object (ExtensionData) for the given or default Horizon connection.
  .NOTES
    Private. Own implementation, independent of Omnissa.Horizon.Helper internals.
  #>
  param(
    [Parameter(Mandatory = $false)]
    $HvServer
  )

  if ($null -eq $HvServer) {
    $HvServer = $global:DefaultHVServers | Select-Object -First 1
    if ($null -eq $HvServer) { return $null }
  }

  if ($HvServer.GetType().Name -ne 'ViewServerImpl') {
    Write-Error "Expected hvServer type is ViewServerImpl, but received: [$($HvServer.GetType().Name)]"
    return $null
  }

  if (-not $HvServer.IsConnected) { return $null }
  $HvServer.ExtensionData
}

function Get-MapEntry {

  <#
  .Synopsis
    Creates MapEntry object to use in updates

  .DESCRIPTION
    Creates MapEntry object to use in updates.
    Unlike the private Get-MapEntry of Omnissa.Horizon.Helper, -Value accepts $null,
    so a property can be cleared. Private to this module; to apply the same behaviour
    to the original cmdlets see 'Patch-HVHelperGetMapEntry.ps1' in the project root.

  .EXAMPLE
    $updates += Get-MapEntry -Key 'Key' -Value 'value'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>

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
#endregion

#region Public functions

function Get-HVADDomainInfo {

  <#
  .SYNOPSIS
    Gets AD domain information from the Horizon Connection Server

  .DESCRIPTION
    Returns the AD domain object registered on the Horizon Connection Server,
    found by its DNS name or NetBIOS name. Use one of the parameters, not both.

  .PARAMETER DNSName
    DNS name of the AD domain

  .PARAMETER NetBIOSName
    NetBIOS name of the AD domain

  .PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet.
    If not specified, the first connection from $Global:DefaultHVServers is used.

  .EXAMPLE
    Get-HVADDomainInfo -DNSName 'domain.local'

  .EXAMPLE
    Get-HVADDomainInfo -NetBIOSName 'DOMAIN'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  param(
    [Parameter(Mandatory = $false)]
    [string]
    $DNSName,

    [Parameter(Mandatory = $false)]
    [string]
    $NetBIOSName,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }

  process {
    if ($DNSName -and $NetBIOSName) {
      Write-Error 'NetBIOSName and DNSName properties must be used separately'
      break
    }
    elseif ($NetBIOSName) {
      $ADDomainInfo = $hvServices.ADDomain.ADDomain_List() | Where-Object { $_.NetBiosName -eq $NetBIOSName }
      if (-not $ADDomainInfo) {
        Write-Error "Could not find a domain with the given NetBIOS name '$NetBIOSName' on the Horizon Connection Server"
        break
      }
    }
    elseif ($DNSName) {
      $ADDomainInfo = $hvServices.ADDomain.ADDomain_List() | Where-Object { $_.DnsName -eq $DNSName }
      if (-not $ADDomainInfo) {
        Write-Error "Could not find a domain with the given DNS name '$DNSName' on the Horizon Connection Server"
        break
      }
    }
  }
  
  end {
    $ADDomainInfo
    [System.gc]::collect()
  }
}

function Get-HVUserOrGroupSummary {

  <#
  .Synopsis
    Returns summary information about a user or group by the given name

  .DESCRIPTION
    Returns summary information about a user or group by the given name

  .PARAMETER Name
    User or Group name

  .PARAMETER hvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Get-HVUserOrGroupSummary -Name 'JohnDoe'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Name,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $QueryDefinition = New-Object Omnissa.Horizon.QueryDefinition -Property @{
      queryEntityType = 'ADUserOrGroupSummaryView'
    }
    $QueryDefinition.filter = New-Object Omnissa.Horizon.QueryFilterEquals -Property @{
      memberName = 'base.name';
      value = $Name
    }
    $ADUserOrGroupSummaryView = ($hvServices.QueryService.QueryService_Query($QueryDefinition)).Results
    if (-not $ADUserOrGroupSummaryView) {
      Write-Error "Could not find a User or Group with the given name '$Name' on the Horizon Connection Server"
      break
    }
  }
  
  end {
    $ADUserOrGroupSummaryView
    [System.gc]::collect()
  }
}

function Get-HVRoleInfo {
  <#
  .Synopsis
    Returns information about a role by the given name

  .DESCRIPTION
    Returns information about a role by the given name

  .PARAMETER Name
    Role name

  .PARAMETER hvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Get-HVRoleInfo -Name 'Administrators'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Name,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
        Write-Error "Could not retrieve ViewApi services from connection object"
        break
    }
  }
  
  process {
    $RoleInfo = $hvServices.Role.Role_List() | Where-Object { $_.Base.Name -like $Name }
    if (-not $RoleInfo) {
        Write-Error "Could not find a Role with the given name '$Name' on the Horizon Connection Server"
        break
    }
  }
  
  end {
    $RoleInfo
    [System.gc]::collect()
  }
}

function Get-HVAccessGroupInfo {
  <#
  .Synopsis
    Returns AccessGroupInfo object for the given name

  .DESCRIPTION
    Returns AccessGroupInfo object for the given name

  .PARAMETER Name
    Access group name

  .PARAMETER hvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Get-HvAccessGroupInfo -Name 'root'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Name,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $AccessGroupInfo = $hvServices.AccessGroup.AccessGroup_List() | Where-Object { $_.Base.Name -like $Name }
    if (-not $AccessGroupInfo) {
      Write-Error "Could not find an AccessGroup with the given name '$Name' on the Horizon Connection Server"
      break
    }
  }
  
  end {
    $AccessGroupInfo
    [System.gc]::collect()
  }
}

function New-HVPermisson {
<#
  .SYNOPSIS
    Creates a new permission on the Horizon Connection Server

  .DESCRIPTION
    Grants a user or group a role scoped to an access group, requires an existing Connect-HVServer session

  .PARAMETER UserOrGroupName
    AD user or group to grant the permission to

  .PARAMETER RoleName
    Horizon role to assign

  .PARAMETER GroupName
    Access group to scope the permission to, defaults to 'root'

  .EXAMPLE
    New-HVPermisson -UserOrGroupName 'DOMAIN\VDI-Admins' -RoleName 'Administrators'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  param(
    [Parameter(Mandatory = $true)]
    [string]
    $UserOrGroupName,

    [Parameter(Mandatory = $true)]
    [string]
    $RoleName,

    [Parameter(Mandatory = $false)]
    [string]
    $GroupName = 'root'
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $UserOrGroupId = (Get-HvUserOrGroupSummary -Name $UserOrGroupName).Id
    $RoleId = (Get-HvRoleInfo -Name $RoleName).Id
    $AccessGroupId = (Get-HvAccessGroupInfo -Name $GroupName).Id
    $PermissionBase = New-Object Omnissa.Horizon.PermissionBase -Property @{
      userOrGroup = $UserOrGroupId;
      role = $RoleId;
      accessGroup = $AccessGroupId
    }
    $hvServices.Permission.Permission_Create($PermissionBase)
  }
  
  end {
    [System.gc]::collect()
  }
}

function Get-HVMachineToPushImage {
  <#
  .SYNOPSIS
    Gets machines with operation 'PUSH_IMAGE' and operationState 'SCHEDULED'
  
  .DESCRIPTION
    Gets machines with operation 'PUSH_IMAGE' and operationState 'SCHEDULED'
    Use the Mask parameter to filter the results by machine name using QueryFilterContains
  
  .PARAMETER Mask
    Machine name mask to filter the results

  .EXAMPLE
    Get-HVMachineToPushImage -Mask 'hrz'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  param(
    [Parameter(Mandatory = $false)]
    [string]
    $Mask
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $QueryService = New-Object Omnissa.Horizon.QueryServiceService
    $Defn = New-Object Omnissa.Horizon.QueryDefinition
    $Defn.queryEntityType = 'MachineDetailsView'
    $Filter = New-Object Omnissa.Horizon.QueryFilterContains
    $Filter.memberName = 'data.name'
    $Filter.Value = $Mask
    $Defn.Filter = $Filter
    $QueryResults = $QueryService.QueryService_Create($hvServices, $defn)
    $Machines = $QueryResults.Results
    $Machines = $QueryResults.Results | Where-Object { ($_.ManagedMachineDetailsData.Operation -eq 'PUSH_IMAGE') -and ($_.ManagedMachineDetailsData.OperationState -eq 'SCHEDULED') }
    if ($QueryResults) {
      $QueryId = $QueryResults.Id
      $QueryService.QueryService_Delete($hvServices, $QueryId)
    }
  }
  
  end {
    $Machines
    [System.gc]::collect()
  }
}

function Set-HVPoolGIVM {
<#
  .SYNOPSIS
    Schedules a push-image operation on a Horizon instant-clone pool

  .DESCRIPTION
    Updates an instant-clone pool with a new golden image (GIVM) and snapshot, resolves them by name and calls Desktop_SchedulePushImage
    Supply NumCPU, RamMB and CPS together to override the clones' hardware, otherwise they inherit the snapshot's specs
    Requires an existing Connect-HVServer session

  .PARAMETER PoolName
    Instant-clone pool to update

  .PARAMETER GIVMName
    Golden image (parent) VM as seen by Horizon in vCenter

  .PARAMETER SnapName
    Snapshot on the golden image VM to push

  .PARAMETER LogoffSetting
    How to treat active sessions: FORCE_LOGOFF or WAIT_FOR_LOGOFF, defaults to WAIT_FOR_LOGOFF

  .PARAMETER AddVTPM
    Whether to add a virtual TPM device to the clones, defaults to $false

  .PARAMETER NumCPU
    Total vCPUs for the override, must be a multiple of CPS and set with RamMB and CPS

  .PARAMETER CPS
    Cores per socket for the override, set with NumCPU and RamMB

  .PARAMETER RamMB
    RAM in MB for the override, set with NumCPU and CPS

  .PARAMETER hvServer
    Horizon Connection Server to use, defaults to the first element of global:DefaultHVServers

  .EXAMPLE
    Set-HVPoolGIVM -PoolName 'InstantPool' -GIVMName 'GoldenImage-Win11' -SnapName 'Snap_2026-03'

    Pushes the snapshot; clones inherit the image's hardware specs

  .EXAMPLE
    Set-HVPoolGIVM -PoolName 'InstantPool' -GIVMName 'GoldenImage-Win11' -SnapName 'Snap_2026-03' -NumCPU 4 -CPS 2 -RamMB 8192 -LogoffSetting FORCE_LOGOFF

    Pushes the snapshot and overrides the clones to 4 vCPUs (2 cores/socket) and 8 GB RAM, forcing active users to log off

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  param(
    [Parameter(Mandatory = $true)]
    [string]
    $PoolName,
    
    [Parameter(Mandatory = $true)]
    [string]
    $GIVMName,

    [Parameter(Mandatory = $true)]
    [string]
    $SnapName,

    [Parameter(Mandatory = $false)]
    [ValidateSet('FORCE_LOGOFF','WAIT_FOR_LOGOFF')]
    [string]$LogoffSetting = 'WAIT_FOR_LOGOFF',

    [Parameter(Mandatory = $false)]
    [bool]
    $AddVTPM = $false,

    [Parameter(Mandatory = $false)]
    [int]
    $NumCPU,

    [Parameter(Mandatory = $false)]
    [int]
    $CPS,

    [Parameter(Mandatory = $false)]
    [int]
    $RamMB
  )
  
  begin {
    $Skip = $false
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $PoolObj = Get-HVPool -PoolName $PoolName
    $PoolId = $PoolObj.Id
    $vcId = $PoolObj.AutomatedDesktopData.VirtualCenter
    $BaseImageId = ( $hvServices.BaseImageVm.BaseImageVm_List($vcId, $null) | Where-Object { $_.Name -eq $GIVMName } ).Id
    if (-not $BaseImageId) {
      Write-Error "Could not find requested VM '$GIVMName'"
      $Skip = $true
      return
    }
    elseif ($BaseImageId.Count -gt 1) {
      Write-Error "Found more than one VM with name '$GIVMName'"
      $Skip = $true
      return
    }
    $SnapId = ($hvServices.BaseImageSnapshot.BaseImageSnapshot_List($BaseImageId) | Where-Object { $_.Name -eq $SnapName }).Id
    if (-not $SnapId) {
      Write-Error "Could not find requested GIVM snaphot '$SnapName' for VM '$GIVMName'"
      $Skip = $true
      return
    }
    elseif ($SnapId.Count -gt 1) {
      Write-Error "Found more than one Snap with name '$SnapName'"
      $Skip = $true
      return
    }
    $Specs = New-Object -TypeName Omnissa.Horizon.DesktopPushImageSpec
    $Specs.ParentVm = $BaseImageId
    $Specs.Snapshot = $SnapId
    $PushSettings = New-Object -TypeName Omnissa.Horizon.DesktopPushImageSettings
    $PushSettings.LogoffSetting = $LogoffSetting
    $PushSettings.AddVirtualTPM = $AddVTPM
    $Specs.Settings = $PushSettings
    if ($NumCPU -or $RamMB -or $CPS ) {
      if ((-not $NumCPU) -or (-not $RamMB) -or (-not $CPS)) {
        Write-Error "NumCPU, RamMB and CPS must all be set together"
        $Skip = $true
        return
      }
      else {
        if ($NumCPU % $CPS -ne 0) {
          Write-Error "NumCPU ($NumCPU) must be a multiple of CPS ($CPS)"
          $Skip = $true
          return
        }
        $ComputeProfile = New-Object -TypeName Omnissa.Horizon.DesktopComputeProfileSpec
        $ComputeProfile.NumCPU = $NumCPU
        $ComputeProfile.Ram = $RamMB
        $ComputeProfile.CoresPerSocket = $CPS
        $Specs.ComputeProfile = $ComputeProfile
      }
    }
    else {
      Write-Host "Computer profile will be inherited from GIVM"
    }
    Write-Host "Scheduling push image for the pool '$PoolName' using values: GIVM '$GIVMName', Snap '$SnapName', NumCPU '$NumCPU', Ram '$RamMB', CPS '$CPS'"
    $Result = $hvServices.Desktop.Desktop_SchedulePushImage($PoolId, $Specs)
  }
  
  end {
    if (-not $Skip) {
      Write-Host 'Push image was succesfully scheduled'
      $Result
    }
  }
}

function Send-HVSessionMessage {
  <#
  .SYNOPSIS
    Sends a message to given Session(s)
  
  .DESCRIPTION
    Sends a message to given Session(s)
    Single SessionID value is also accepted for SessionID parameter
  
  .PARAMETER SessionID
    Single SessionID to send the Message
  
  .PARAMETER SessionIDs
    Array of $SessionIDs to send the Message

  .PARAMETER Type
    Message type. Possible values: 'INFO', 'WARNING', 'ERROR'
  
  .PARAMETER Message
    Message text to send

  .EXAMPLE
    Send-HVSessionMessage -SessionIDs $SessionIDs -Type 'INFO' -Message 'This is a test message'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  param(
    [Parameter(Mandatory = $false)]
    [Omnissa.Horizon.SessionId]
    $SessionID,

    [Parameter(Mandatory = $false)]
    [Omnissa.Horizon.SessionId[]]
    $SessionIDs,

    [Parameter(Mandatory = $true)]
    [string]
    $Type,

    [Parameter(Mandatory = $true)]
    [string]
    $Message
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
    if ((-not $SessionID) -and (-not $SessionIDs)) {
      Write-Error 'Either SessionID or SessionIDs parameter must be provided'
      break
    }
    if ($SessionID -and $SessionIDs) {
      Write-Error 'SessionID and SessionIDs parameters can not be used together'
      break
    }
  }
  
  process {
    if ($SessionID) {
      $hvServices.Session.Session_SendMessage($SessionID, $Type, $Message)
    }
    if ($SessionIDs) {
      $hvServices.Session.Session_SendMessages($SessionIDs, $Type, $Message)
    }
    

  }
  
  end {
    [System.gc]::collect()
  }
}

function Disconnect-HVSession {
  <#
  .SYNOPSIS
    Disconnects given SessionIDs
  
  .DESCRIPTION
    Disconnects given SessionIDs
    Use SessionID property to pass single value
    Otherwise use SessionIDs

  .PARAMETER SessionID
    Single SessionID value to disconnect
  
  .PARAMETER SessionIDs
    Array of SessionIDs to disconnect

  .PARAMETER Force
    With 'Force' operation will also log off all the locked sessions
    Defaults to $true

  .EXAMPLE
    Disconnect-HVSession -SessionIDs $SessionIDs

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  param(
    [Parameter(Mandatory = $false)]
    [Omnissa.Horizon.SessionId]
    $SessionID,

    [Parameter(Mandatory = $false)]
    [Omnissa.Horizon.SessionId[]]
    $SessionIDs,

    [Parameter(Mandatory = $false)]
    [bool]
    $Force = $true
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
    if ((-not $SessionID) -and (-not $SessionIDs)) {
      Write-Error 'Either SessionID or SessionIDs parameter must be provided'
      break
    }
    if ($SessionID -and $SessionIDs) {
      Write-Error 'SessionID and SessionIDs parameters can not be used together'
      break
    }
  }
  
  process {
    if ($SessionID) {
      if ($Force) {
        $hvServices.Session.Session_LogoffForced($SessionID)
      }
      else {
        $hvServices.Session.Session_Logoff($SessionID)
      }
    }
    if ($SessionIDs) {
      if ($Force) {
        $hvServices.Session.Session_LogoffSessionsForced($SessionIDs)
      }
      else {
        $hvServices.Session.Session_LogoffSessions($SessionIDs)
      }
    }
  }
  
  end {
    [System.gc]::collect()
  }
}

function Set-HVCEIP {
  <#
  .Synopsis
    Sets or changes the CEIP on the Horizon Connection Server

  .DESCRIPTION
    Sets or changes the CEIP on the Horizon Connection Server

  .PARAMETER Enabled
    Parameter to enable or disable CEIP
    Using $false also sets other properties to $null

  .PARAMETER CompanySize
    The size of the company. Possible options in ValidateSet

  .PARAMETER Geolocation
    The geolocation of the company. Possible options in ValidateSet

  .PARAMETER Vertical
    The vertical of the company. Possible options in ValidateSet

  .PARAMETER hvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
      Set-HVCEIP -Enabled $false

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
      SupportsShouldProcess = $false,
      ConfirmImpact = 'High'
  )]
  
  param(
    [Parameter(Mandatory = $false)]
    [boolean]
    $Enabled,

    [Parameter(Mandatory = $false)]
    [ValidateSet('SIZE_1_100', 'SIZE_101_500', 'SIZE_501_1000', 'SIZE_1001_5000', 'SIZE_5001_10000', 'SIZE_10001')]
    $CompanySize,

    [Parameter(Mandatory = $false)]
    [ValidateSet('AFRICA', 'AMERICA_NORTH', 'AMERICA_SOUTH_CENTRAL', 'ASIA_PACIFIC', 'AUSTRALIA', 'EUROPE', 'MIDDLE_EAST')]
    $Geolocation,

    [Parameter(Mandatory = $false)]
    [ValidateSet('AGRICULTURE', 'BANKING_FINANCE', 'BUSINESS_SERVICES', 'COMMUNICATIONS', 'CONSTRUCTION', 'EDUCATION', 'ENERGY_MINING', `
      'GOV_FEDERAL_NATIONAL', 'GOV_STATE_LOCAL', 'HEALTH_CARE', 'HIGH_TECH', 'LIFE_SCIENCES', 'MANUFACTURE_DISCRETE', `
      'MANUFACTURE_PROCESS', 'MANUFACTURING_DISCRETE', 'MANUFACTURING_PROCESS', 'MEDIA_ENTERTAINMENT', `
      'OTHER', 'PHARMACEUTICAL', 'RETAIL_WHOLESALE', 'SERVICES', 'TRANSPORTATION', 'UTILITIES')]
    $Vertical,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }

  process {
    $updates = @()

    if ($PSBoundParameters.ContainsKey('Enabled')) {
      $updates += Get-MapEntry -Key 'enabled' -Value $Enabled
      if (-not $Enabled) {
        $updates += Get-MapEntry -Key 'companySize' -Value $null
        $updates += Get-MapEntry -Key 'geolocation' -Value $null
        $updates += Get-MapEntry -Key 'vertical' -Value $null
      }
    }

    if ($PSBoundParameters.ContainsKey('CompanySize')) {
      if ($PSBoundParameters.ContainsKey('Enabled')) {
        if ($Enabled) {
          $updates += Get-MapEntry -Key 'companySize' -Value $CompanySize
        }
      }
      else {
        $EnabledOnServer = $hvServices.CEIP.CEIP_Get().Enabled
        if ($EnabledOnServer) {
          $updates += Get-MapEntry -Key 'companySize' -Value $CompanySize
        }
        else {
          Write-Error 'Could not set CompanySize because Enabled is set to $false on the server'
          break
        }
      }
    }

    if ($PSBoundParameters.ContainsKey('Geolocation')) {
      if ($PSBoundParameters.ContainsKey('Enabled')) {
        if ($Enabled) {
          $updates += Get-MapEntry -Key 'geolocation' -Value $Geolocation
        }
      }
      else {
        $EnabledOnServer = $hvServices.CEIP.CEIP_Get().Enabled
        if ($EnabledOnServer) {
          $updates += Get-MapEntry -Key 'geolocation' -Value $Geolocation
        }
        else {
          Write-Error 'Could not set Geolocation because Enabled is set to $false on the server'
          break
        }
      }
    }

    if ($PSBoundParameters.ContainsKey('Vertical')) {
      if ($PSBoundParameters.ContainsKey('Enabled')) {
        if ($Enabled) {
          $updates += Get-MapEntry -Key 'vertical' -Value $Vertical
        }
      }
      else {
        $EnabledOnServer = $hvServices.CEIP.CEIP_Get().Enabled
        if ($EnabledOnServer) {
          $updates += Get-MapEntry -Key 'vertical' -Value $Vertical
        }
        else {
          Write-Error 'Could not set Vertical because Enabled is set to $false on the server'
          break
        }
      }
    }

    if ($updates) {
      $hvServices.CEIP.CEIP_Update($updates)
    }
  }
  
  end {
    $updates
    [System.gc]::collect()
  }
}

function Set-HVEventDatabase {
  <#
  .Synopsis
    Registers or changes a Horizon Connection Server Event database

  .DESCRIPTION
    Registers or changes a Horizon Connection Server Event database

  .PARAMETER Server
    Name of the database server (Required)

  .PARAMETER Databasetype
    Database type, possible options: MYSQL, SQLSERVER, ORACLE, POSTGRESQL. Defaults to SQLSERVER

  .PARAMETER DatabasePort
    Port number on the database server to which View will send events. Defaults to 1433

  .PARAMETER Databasename
    Name of the Database (required)

  .PARAMETER TablePrefix
    Prefix to use for the Event Databse. Allowed characters are letters, numbers, and the characters @, $, #,  _, and may not be longer than 6 characters

  .PARAMETER UserName
    UserName to connect to the database (required)

  .PARAMETER Password
    Password of the user connecting to the database in Securestring format
    Can be created with:  $password = Read-Host 'Domain Password' -AsSecureString

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Set-HVEventDatabase -server SERVER@domain -database DATABASENAME -username USER@domain -password $password

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>

  [CmdletBinding(
    SupportsShouldProcess = $false,
    ConfirmImpact = 'High'
  )]

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Server,

    [Parameter(Mandatory = $false)]
    [int]
    $Port = 1433,

    [Parameter(Mandatory = $false)]
    [ValidateSet('MYSQL', 'SQLSERVER', 'ORACLE', 'POSTGRESQL')]
    [string]
    $DatabaseType = 'SQLSERVER',

    [Parameter(Mandatory = $true)]
    [string]
    $DatabaseName,

    [Parameter(Mandatory = $false)]
    [string][ValidateLength(1, 6)]
    $TablePrefix,

    [Parameter(Mandatory = $true)]
    [String]
    $UserName,

    [Parameter(Mandatory = $true)]
    [securestring]
    $Password,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )

  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
        Write-Error "Could not retrieve ViewApi services from connection object"
        break
    }
  }

  process {
    $temppw = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($password)
    $plainedbPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($temppw)
    $dbPassword = New-Object Omnissa.Horizon.SecureString
    $enc = [system.Text.Encoding]::UTF8
    $dbPassword.Utf8String = $enc.GetBytes($plainedbPassword)

    $eventService = New-Object Omnissa.Horizon.EventDatabaseService
    $eventServiceHelper = $eventService.getEventDatabaseInfoHelper()
    $eventDatabase = New-Object Omnissa.Horizon.EventDatabaseSettings
    $eventDatabase.Server = $Server
    $eventDatabase.Type = $DatabaseType
    $eventDatabase.Port = $Port
    $eventDatabase.Name = $DatabaseName
    $eventDatabase.Username = $UserName
    if ($TablePrefix) {
        $eventDatabase.tablePrefix = $tableprefix
    }
    $eventDatabase.Password = $dbPassword

    $eventServiceHelper.setDatabase($eventDatabase)
    $eventServiceHelper.setsettings($eventSettings)
    $eventService.update($hvServices, $eventServiceHelper)
  }
  end {
    [System.gc]::collect()
  }
}

function Set-HVEventSettings {
  <#
  .Synopsis
    Changes a Horizon Connection Server Event settings

    .DESCRIPTION
    Changes a Horizon Connection Server Event settings
    Existing settings will be preserved if not given in the parameters

  .PARAMETER ShowEventsForTime
    Time to show the events for. Possible options are ONE_WEEK, TWO_WEEKS, THREE_WEEKS, ONE_MONTH,TWO_MONTHS, THREE_MONTHS, SIX_MONTHS

  .PARAMETER ClassifyEventsAsNewForDays
    Time in days to classify events for new. Range 1-3

  .PARAMETER AdminEventsCount
    Number of events administrator can see in admin console. Range >= 1. Defaults to 2000

  .PARAMETER $TimingProfilerDataLife
    Timing Profiler data will be kept in Database for a time based on the value. Range 1-7

    .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

    .EXAMPLE
    Set-HVEventSettings -ShowEventsForTime 'ONE_WEEK'

    .NOTES
      Author                      : Roman Kovalev
      Author email                : kovalevomik@gmail.com
      Version                     : 1.0
  
      ===Tested Against Environment====
      Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
      PowerCLI Version            : PowerCLI 13.1
      PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
      SupportsShouldProcess = $false,
      ConfirmImpact = 'High'
  )]
  
  param(
    [Parameter(Mandatory = $false)]
    [ValidateSet('ONE_WEEK', 'TWO_WEEKS', 'THREE_WEEKS', 'ONE_MONTH', 'TWO_MONTHS', 'THREE_MONTHS', 'SIX_MONTHS')]
    [string]
    $ShowEventsForTime,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 3)]
    [int]
    $ClassifyEventsAsNewForDays,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, [int]::MaxValue)]
    [int]
    $AdminEventsCount,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 7)]
    [int]
    $TimingProfilerDataLife,

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }

  process { 
    $updates = @()

    $eventSettings = $hvServices.EventDatabase.EventDatabase_Get().Settings
    if ($ShowEventsForTime) {
      $eventSettings.ShowEventsForTime = $ShowEventsForTime
    }
    if ($ClassifyEventsAsNewForDays) {
      $eventSettings.ClassifyEventsAsNewForDays = $ClassifyEventsAsNewForDays
    }
    if ($AdminEventsCount) {
      $eventSettings.AdminEventsCount = $AdminEventsCount
    }
    if ($TimingProfilerDataLife) {
      $eventSettings.TimingProfilerDataLongevity = $TimingProfilerDataLife
    }
    $updates += Get-MapEntry -key 'settings' -value $eventSettings

    $hvServices.EventDatabase.EventDatabase_Update($updates)

    }

  end {
    [System.gc]::collect()
  }
}

function Set-HVFileLog {
  <#
  .Synopsis
    Registers or changes a Horizon Connection Server File system events' settings

    .DESCRIPTION
    Registers or changes a Horizon Connection Server File system events' settings

  .PARAMETER Type
    Define when file log will enabled. Possible options ALWAYS, ON_ERROR, NEVER. Defaults to "ON_ERROR"

  .PARAMETER Path
    The remote UNC path for syslog to move files. If null, logs are local only

  .PARAMETER UserName
    The remote UNC user name.

  .PARAMETER Password
    The remote UNC password. This field is required if $UserName is set
    Can be created with:
    $Password = Read-Host 'password' -AsSecureString
    $Password = ConvertTo-SecureString -String 'password' -AsPlainText -Force

  .PARAMETER Domain
    The remote UNC domain.

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Set-HVFileLog -Type 'ALWAYS'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
    [CmdletBinding(
      SupportsShouldProcess = $false,
      ConfirmImpact = 'High'
    )]
  
  param(
    [Parameter(Mandatory = $false)]
    [ValidateSet('ALWAYS', 'ON_ERROR', 'NEVER')]
    [string]
    $Type,

    [Parameter(Mandatory = $false)]
    [string]
    $Path,

    [Parameter(Mandatory = $false)]
    [string]
    $UserName,

    [Parameter(Mandatory = $false)]
    [securestring]
    $Password,

    [Parameter(Mandatory = $false)]
    [string]
    $Domain,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
        Write-Error "Could not retrieve ViewApi services from connection object"
        break
    }
  }
  
  process {
    $updates = @()
    if ($Type -eq 'ALWAYS') {
      $updates += Get-MapEntry -key 'fileData.enabled' -value $true
      $updates += Get-MapEntry -key 'fileData.enabledOnError' -value $false
    }
    elseif ($Type -eq 'ON_ERROR') {
      $updates += Get-MapEntry -key 'fileData.enabled' -value $false
      $updates += Get-MapEntry -key 'fileData.enabledOnError' -value $true
    }
    elseif ($Type -eq 'NEVER') {
      $updates += Get-MapEntry -key 'fileData.enabled' -value $false
      $updates += Get-MapEntry -key 'fileData.enabledOnError' -value $false
    }
    if ($Path) {
      $updates += Get-MapEntry -key 'fileData.uncPath' -value $Path
    }
    if ($UserName) {
      $updates += Get-MapEntry -key 'fileData.uncUserName' -value $UserName
      if ($Password) {
        $tempPassword = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
        $plainePassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($tempPassword)
        $uncPassword = New-Object Omnissa.Horizon.SecureString
        $enc = [system.Text.Encoding]::UTF8
        $uncPassword.Utf8String = $enc.GetBytes($plainePassword)
        $updates += Get-MapEntry -key 'fileData.uncPassword' -value $uncPassword
      }
      else {
        Write-Error "Password required"
        break
      }
    }
    if ($Domain) {
      $updates += Get-MapEntry -key 'fileData.uncDomain' -value $Domain
    }
    if ($updates) {
      $hvServices.Syslog.Syslog_Update($updates)
    }
  }
  
  end {
    [System.gc]::collect()
  }
}

function New-HVvCenterServer {
  <#
  .Synopsis
    Registers new vCenter Server on the Horizon Connection Server

    .DESCRIPTION
    Registers new vCenter Server on the Horizon Connection Server

  .PARAMETER Server
    FQDN of the vCenter server

  .PARAMETER Port
    Port of the server to connect to. Range 1-65535. Defaults to 443

  .PARAMETER UseSSL
    Should SSL be used when connecting to the server? Defaults to $true

  .PARAMETER AcceptUntrustedCert
    Allow or not to use an untrusted certificate. Defaults to $false

  .PARAMETER UserName
    User name to use for the connection
    Example 'domain\user'

  .PARAMETER Password
    Password to use for the connection
    Can be created with:
    $Password = Read-Host 'password' -AsSecureString
    $Password = ConvertTo-SecureString -String 'password' -AsPlainText -Force

  .PARAMETER Description
    Human readable description of the virtual center instance. Maximum length of 1024 characters

  .PARAMETER DisplayName
    Human readable display name of the virtual center instance. Maximum length of 256 characters

  .PARAMETER MaxProvision
    Maximum concurrent virtual center provisioning operations. Range 1-99999. Defaults to 20

  .PARAMETER MaxPower
    Maximum concurrent virtual center power operations. Range 1-99999. Defaults to 50

  .PARAMETER MaxMaintenance
    Maximum concurrent view composer refit operations. Range 1-1024. Defaults to 12

  .PARAMETER MaxICEProvision
    Maximum concurrent instant clone engine provisioning operations. Range >1. Defaults to 20

  .PARAMETER SAEnabled
    Is View Storage Accelerator enabled? Defaults to $true

  .PARAMETER SACacheSize
    Default size of the cache in megabytes. Range 100-32768. Defaults to 1024

  .PARAMETER ReclamationEnabled
    Is Storage Efficiency Sparse (seSparse) reclamation enabled? Defaults to $true

  .PARAMETER DeploymentType
    Describes the type of VCenter deployment. Possible options GENERAL, AWS, AZURE, DELLEMC, GOOGLE, ORACLE. Defaults to GENERAL

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    New-HVvCenterServer -Server 'vcs.domain.com' -User 'domain\user' -Password $vCPassword

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
      SupportsShouldProcess = $false,
      ConfirmImpact = 'High'
  )]

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Server,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 65535)]
    [int]
    $Port = 443,

    [Parameter(Mandatory = $false)]
    [ValidateSet('VIRTUAL_CENTER', 'VIEW_COMPOSER')]
    [string]
    $ServerType = 'VIRTUAL_CENTER',

    [Parameter(Mandatory = $false)]
    [boolean]
    $UseSSL = $true,

    [Parameter(Mandatory = $false)]
    [boolean]
    $AcceptUntrustedCert = $false,

    [Parameter(Mandatory = $true)]
    [string]
    $UserName,

    [Parameter(Mandatory = $true)]
    [securestring]
    $Password,

    [Parameter(Mandatory = $false)]
    [ValidateLength(1, 1024)]
    [string]
    $Description,

    [Parameter(Mandatory = $false)]
    [ValidateLength(1, 256)]
    [string]
    $DisplayName,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 99999)]
    [int]
    $MaxProvision = 20,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 99999)]
    [int]
    $MaxPower = 50,

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 1024)]
    [int]
    $MaxMaintenance = 12,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 99999)]
    [int]
    $MaxICEProvision = 20,

    [Parameter(Mandatory = $false)]
    [boolean]
    $SAEnabled = $true,

    [Parameter(Mandatory = $false)]
    [ValidateRange(100, 32768)]
    [int]
    $SACacheSize = 1024,

    [Parameter(Mandatory = $false)]
    [boolean]
    $ReclamationEnabled = $true,

    [Parameter(Mandatory = $false)]
    [ValidateSet('GENERAL', 'AWS', 'AZURE', 'DELLEMC', 'GOOGLE', 'ORACLE')]
    [string]
    $DeploymentType = 'GENERAL',

    [Parameter(Mandatory = $false)]
    $hvServer = $null
  )
  
    begin {
      $hvServices = Get-ViewAPIService -hvServer $hvServer
      if ($null -eq $hvServices) {
        Write-Error "Could not retrieve ViewApi services from connection object"
        break
      }
    }
  
  process {
    $tempPassword = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    $plainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($tempPassword)
    $vCPassword = New-Object Omnissa.Horizon.SecureString
    $enc = [system.Text.Encoding]::UTF8
    $vCPassword.Utf8String = $enc.GetBytes($plainPassword)

    $serverSpec = New-Object Omnissa.Horizon.ServerSpec -Property @{
      serverName = $Server;
      port = $Port;
      useSSL = $UseSSL;
      userName = $UserName;
      password = $vCPassword;
      serverType = $ServerType
    }

    $virtualCenterConcurrentOperationLimits = New-Object Omnissa.Horizon.VirtualCenterConcurrentOperationLimits -Property @{
      vcProvisioningLimit = $MaxProvision;
      vcPowerOperationsLimit = $MaxPower;
      viewComposerMaintenanceLimit = $MaxMaintenance;
      instantCloneEngineProvisioningLimit = $MaxICEProvision
    }
  
    $virtualCenterStorageAcceleratorData = New-Object Omnissa.Horizon.VirtualCenterStorageAcceleratorData -Property @{
      enabled = $SAEnabled;
      defaultCacheSizeMB = $SACacheSize
    }
  
    $CertificateValidate = $hvServices.Certificate.Certificate_Validate($serverSpec)
    if ($CertificateValidate) {
      if ($CertificateValidate.InvalidReasons.Contains('NOT_TRUSTED')) {
        if ($AcceptUntrustedCert ) {
          $certificateThumbprint = New-Object Omnissa.Horizon.CertificateThumbprint -Property @{
            sslCertThumbprint = $CertificateValidate.certificate
            sslCertThumbprintAlgorithm = $CertificateValidate.certificateEncoding
          }
        }
        else {
          Write-Error 'The vCenter certificate is not trusted. Use AcceptUntrustedCert to force it'
          break
        }
      }
      else {
        Write-Error "The vCenter certificate is not OK. Reason: $($CertificateValidate.InvalidReasons)"
        break
      }
    }
    else {
      $CertificateThumbprint = $null
    }
  
    $virtualCenterSpec = New-Object Omnissa.Horizon.VirtualCenterSpec -Property @{
      ServerSpec = $serverSpec;
      description = $Description;
      displayName = $DisplayName;
      certificateOverride = $certificateThumbprint
      limits = $virtualCenterConcurrentOperationLimits;
      storageAcceleratorData = $virtualCenterStorageAcceleratorData;
      seSparseReclamationEnabled = $ReclamationEnabled;
      deploymentType = $DeploymentType
    }

    $hvServices.VirtualCenter.VirtualCenter_Create($virtualCenterSpec)

  }

  end {
    [System.gc]::collect()
  }
}

function Remove-HVvCenterServer {
  <#
  .Synopsis
    Removes vCenter Server from Horizon Connection Server using vCenter name

    .DESCRIPTION
    Removes vCenter Server from Horizon Connection Server using vCenter name

  .PARAMETER Server
    FQDN of the vCenter server

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Remove-HVvCenterServer -Server 'vcs.domain.com'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
        SupportsShouldProcess = $false,
        ConfirmImpact = 'High'
  )]

  param(
    [Parameter(Mandatory = $true)]
    [string]
    $Server,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )

  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $Servers = $hvServices.VirtualCenter.VirtualCenter_List()
    if ($Servers.serverSpec.ServerName.Contains($Server)) {
      foreach ($Item in $Servers) {
        if ($Item.serverSpec.serverName -eq $Server) {
          $hvServices.VirtualCenter.VirtualCenter_Delete($($Item.Id))
        }
      }
    }
    else {
      Write-Error "Could not find a vCenter server with the given name $Server"
      break
    }
  }
  
  end {
    [System.gc]::collect()
  }
}

function New-HVDomainAccount {
  <#
  .Synopsis
    Adds an Instant Clone Engine Domain Admin account to the Horizon Connection Server

  .DESCRIPTION
    Adds an Instant Clone Engine Domain Admin account to the Horizon Connection Server

  .PARAMETER UserName
    Logon user name. This user must not be associated with another instant clone domain administrator on the same domain

  .PARAMETER Password
    TLogon password.
    Can be created with:
    $Password = Read-Host 'password' -AsSecureString
    $Password = ConvertTo-SecureString -String 'password' -AsPlainText -Force

  .PARAMETER DomainNetBios
    Domain NetBios of an administrator account. If no value is passed, the first domain found on the server will be selected by default

  .PARAMETER DomainDNS
    Domain DNS name of an administrator account. If no value is passed, the first domain found on the server will be selected by default

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    New-HVDomainAccount -Enabled $true -Comp

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
    SupportsShouldProcess = $false,
    ConfirmImpact = 'High'
  )]
  
  param(
    [Parameter(Mandatory = $true)]
    [string]
    $UserName,

    [Parameter(Mandatory = $true)]
    [securestring]
    $Password,

    [Parameter(Mandatory = $false)]
    [string]
    $DomainNetBios,

    [Parameter(Mandatory = $false)]
    [string]
    $DomainDNS,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )
  
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    if ($DomainNetBios -and $DomainDNS) {
      Write-Error 'DomainNetBios and DomainDNS properties must be used separately'
      break
    }
    elseif ($DomainNetBios) {
      $DomainId = (Get-HVADDomainInfo -NetBIOSName $DomainNetBios).Id
    }
    elseif ($DomainDNS) {
      $DomainId = (Get-HVADDomainInfo -DNSName $DomainDNS).Id
    }
    else {
      $DomainId = $hvServices.ADDomain.ADDomain_List()[0].Id
    }

    $tempPassword = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    $plainePassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($tempPassword)
    $ICEPassword = New-Object Omnissa.Horizon.SecureString
    $enc = [system.Text.Encoding]::UTF8
    $ICEPassword.Utf8String = $enc.GetBytes($plainePassword)

    $instantCloneEngineDomainAdministratorBase = New-Object Omnissa.Horizon.InstantCloneEngineDomainAdministratorBase -Property @{
      domain = $DomainId;
      userName = $UserName;
      password = $ICEPassword
    }

    $instantCloneEngineDomainAdministratorSpec = New-Object Omnissa.Horizon.InstantCloneEngineDomainAdministratorSpec -Property @{
      base = $instantCloneEngineDomainAdministratorBase
    }
  
    $hvServices.InstantCloneEngineDomainAdministrator.InstantCloneEngineDomainAdministrator_Create($instantCloneEngineDomainAdministratorSpec)

  }
  
  end {
    [System.gc]::collect()
  }
}

function Remove-HVDomainAccount {
  <#
  .Synopsis
    Removes an Instant Clone Engine Domain Admin account from the Horizon Connection Server

  .DESCRIPTION
    Removes an Instant Clone Engine Domain Admin account from the Horizon Connection Server

  .PARAMETER UserName
    Logon user name

  .PARAMETER DomainDNS
    Domain DNS name of an administrator accoun

  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE
    Remove-HVDomainAccount -UserName 'username' -DomainDNS 'exmaple.domain.com'

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
    SupportsShouldProcess = $false,
    ConfirmImpact = 'High'
  )]
  
  param(
    [Parameter(Mandatory = $true)]
    [string]
    $UserName,

    [Parameter(Mandatory = $true)]
    [string]
    $DomainDNS,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )
  
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $ICAList = $hvServices.InstantCloneEngineDomainAdministrator.InstantCloneEngineDomainAdministrator_List()
    $ICADomaindAccountId = ($ICAList | Where-Object {$_.Base.UserName -eq $UserName -and $_.NamesData.DnsName -eq $DomainDNS}).Id
    $hvServices.InstantCloneEngineDomainAdministrator.InstantCloneEngineDomainAdministrator_Delete($ICADomaindAccountId)
  }
  
  end {
    [System.gc]::collect()
  }
}
  
function Set-HVGlobalSettingsGeneral {
  <#
  .SYNOPSIS
    Sets the General Global Settings on the Horizon Connection Server
  
  .DESCRIPTION
    Sets the General Global Settings on the Horizon Connection Server
  
  .PARAMETER ClientMaxSessionTimePolicy
    Client max session lifetime policy
    "TIMEOUT_AFTER" Indicates that the client session times out after a configurable session length (in minutes)
    "NEVER" Indicates no absolute client session length (sessions only end due to inactivity)
    Using "TIMEOUT_AFTER" also sets ClientMaxSessionTimeMinutes to 600 by default
    Using "TIMEOUT_AFTER" also sets DisconnectMessage to 'Your session has expired. Please re-connect to the portal and restart the session.' by default
  
  .PARAMETER ClientMaxSessionTimeMinutes
    Determines how long a user can keep a session open after logging in to View Connection Server
    The value is set in minutes. When a session times out, the session is terminated and the View client is disconnected from the resource
    Range 5-999999
    Will be set to 600 if not set directly and ClientMaxSessionTimePolicy is set to "TIMEOUT_AFTER"  
  
  .PARAMETER ClientIdleSessionTimeoutPolicy
    Specifies the policy for the maximum time that a that a user can be idle before the broker takes measure to protect the session
    "TIMEOUT_AFTER" Indicates that the user session can be idle for a configurable max time (in minutes) before the broker takes measure to protect the session
    "NEVER" Indicates that the client session is never locked
  
  .PARAMETER ClientIdleSessionTimeoutMinutes
    Determines how long a that a user can be idle before the broker takes measure to protect the session. The value is set in minutes
    Range 5-999999
    Will be set to 15 if not set directly and ClientIdleSessionTimeoutPolicy is set to "TIMEOUT_AFTER"
    Client Idle timeout for application resources should be shorter than the client session timeout interval ClientSessionTimeoutMinutes.

  .PARAMETER ClientSessionTimeoutMinutes
    Determines the maximum length of time that a Broker session will be kept active if there is no traffic between a client and the Broker. The value is set in minutes
    Range >5

  .PARAMETER DesktopSSOTimeoutPolicy
    The single sign on setting for when a user connects to View Connection Server
    "DISABLE_AFTER" SSO is disabled the specified number of minutes after a user connects to View Connection Server
    "DISABLED" Single sign on is always disabled
    "ALWAYS_ENABLED" Single sign on is always enabled
    Using "TIMEOUT_AFTER" also sets DesktopSSOTimeoutMinutes to 15 by default
  
  .PARAMETER DesktopSSOTimeoutMinutes
    SSO is disabled the specified number of minutes after a user connects to View Connection Server
    Range 1-999999
    Will be set to 15 if not set directly and DesktopSSOTimeoutPolicy is set to "DISABLE_AFTER"

  .PARAMETER SsoDiscardConnectionType
    The type of connection for which the single sign on discard timeout minutes desktopSSOTimeoutMinutes should be appliedr
    "NONE" Indicates the connections from client devices on neither private networks nor non-private networks
    "INTERNAL" Indicates the connections from client devices on private networks
    "EXTERNAL Indicates the connections from client devices on non-private networks
    "BOTH" Indicates the connections from client devices both on private and non-private networks
  
  .PARAMETER ApplicationSSOTimeoutPolicy
    The single sign on timeout policy for application sessions
    "DISABLE_AFTER" SSO is disabled the specified number of minutes after a user connects to View Connection Server
    "DISABLED" Single sign on is always disabled
    "ALWAYS_ENABLED" Single sign on is always enabled
    Using "TIMEOUT_AFTER" also sets ApplicationSSOTimeoutMinutes to 15 by default
  
  .PARAMETER ApplicationSSOTimeoutMinutes
    SSO is disabled the specified number of minutes after a user connects to View Connection Server
    Range 1-999999
    Will be set to 15 if not set directly and DesktopSSOTimeoutPolicy is set to "DISABLE_AFTER"
  
  .PARAMETER ViewAPISessionTimeoutMinutes
    Determines how long (in minutes) an idle View API session continues before the session times out
    Setting the View API session timeout to a high number of minutes increases the risk of unauthorized use of View API
    Use caution when you allow an idle session to persist a long time
    Range 10-4320

  .PARAMETER DisplayPreLoginMessage
    Indicates whether to show a disclaimer or other message when the View Client user logs in
    This change will take effect on next login for each user
    $true or $false
  
  .PARAMETER PreLoginMessage
    Displays a disclaimer or another message to View Client users when they log in. No message will be displayed if this is null.
  
  .PARAMETER DisplayWarningBeforeForcedLogoff
    Displays a warning message when users are forced to log off because a scheduled or immediate update such as a machine-refresh operation is about to start
    $true or $false
    Using $true also sets ForcedLogoffTimeoutMinutes to 5 by default
    Using $true also sets ForcedLogoffMessage to 'Your desktop is scheduled for an important update and will shut down in 5 minutes. Please save any unsaved work now.' by default

  .PARAMETER ForcedLogoffTimeoutMinutes
    The number of minutes to wait after the warning is displayed and before logging off the user.
    Range 1-999999
    Will be set to 5 if not set directly and DisplayWarningBeforeForcedLogoff is set to $true

  .PARAMETER ForcedLogoffMessage
    The warning to be displayed before logging off the user
    Will be set to 'Your desktop is scheduled for an important update and will shut down in 5 minutes. Please save any unsaved work now.' if not set directly and DisplayWarningBeforeForcedLogoff is set to $true
  
  .PARAMETER EnableServerInSingleUserMode
    Permits certain RDSServer operating systems to be used for non-RDS Desktops
    $rue or $false

  .PARAMETER StoreCALOnBroker
    Used for configuring whether or not to store the RDS Per Device CAL on Broker
    $true or $false

  .PARAMETER StoreCALOnClient
    Used for configuring whether or not to store the RDS Per Device CAL on client devices. This value can be true only if the storeCALOnBroker is true
    $true or $false
  
  .PARAMETER EnableUIUsernameCaching
    For UI based clients:
      if $true, UI clients should show a "Remember me" check box option on login page
      if $false, UI clients should not show the "Remember me" check box option on login page
    Non UI based clients should ignore this property

  .PARAMETER ConsoleSessionTimeoutMinutes
    Determines how long (in minutes) an idle admin console session continues before the session times out
    Range 10-4320

  .PARAMETER EnableAutomaticStatusUpdates
    Enable updation of the global status of the application periodically. The Dashboard Information is also updated at regular intervals when Dashboard page is active
    $true or $false

  .PARAMETER SendDomainList
    Indicates whether the domain list will be sent to the client
    Since domain list will be sent before user is authenticated with server, it could disclose domain information to external users
    $true or $false

  .PARAMETER EnableCredentialCleanupForHTMLAccess
    Indicates whether to clean up broker session credentials when one tab connecting to remote desktop/app is closed
    $true or $false

  .PARAMETER HideServerInformationInClient
    Indicates whether to hide the server URL in the client user interface
    $true or $false

  .PARAMETER HideDomainListInClient
    Whether to hide the list of domains in the client user interface
    If value set to $true, the user will need to provide a UPN (e.g. user@domain) or a logon name in the format domain\\user when logging in
    $true or $false

  .PARAMETER EnableMultiFactorReAuth
    Enable/Disable multifactor re-authentication. Enabling this would prompt end user with RSA/RADIUS screen after idle session timeout during unlock
    This would have no effect if 2-factor authentication is disabled
    $true or $false

  .PARAMETER DisconnectWarningTime
    The time prior to the forcibly disconnect timeout when a warning message would be shown by the client
    Range 0-999999
    If it greater than 0 "DisconnectWarningMessage" will be set to 'Your virtual session is going to be logged off. Please save your work.' by default

  .PARAMETER DisconnectWarningMessage
    The warning to be displayed before forcibly disconnect timeout
    Will be set to 'Your virtual session is going to be logged off. Please save your work.' if not set directly and DisconnectWarningTime is greater than 0

  .PARAMETER DisconnectMessage
    The message to be displayed at the time of forced disconnect
    Will be set to 'Your session has expired. Please re-connect to the portal and restart the session.' if not set directly and ClientMaxSessionTimePolicy is set to "TIMEOUT_AFTER"

  .PARAMETER DisplayPreLoginAdminBanner	
    Enable/Disable the display of prelogin banner before user logins to Horizon Admin Console
    $true or $false
    Using $true also sets PreLoginAdminBannerHeader to 'Attention'
    Using $true also sets PreLoginAdminBannerMessage to 'On proceeding, you agree that you fully comply with the laws of this organisation.'

  .PARAMETER PreLoginAdminBannerHeader
    The banner header to be displayed before user logins to Horizon Admin Console
    Will be set to 'Attention' if not set directly and DisplayPreLoginAdminBanner is set to $true

  .PARAMETER PreLoginAdminBannerMessage
    The banner message to be displayed before user logins to Horizon Admin Console
    Will be set to 'On proceeding, you agree that you fully comply with the laws of this organisation.' if not set directly and DisplayPreLoginAdminBanner is set to $true

  .PARAMETER EnforceCsrfProtection
    Restricts XML-API usage to safer clients which support CSRF protection
    $true or $false

  .PARAMETER EnforceE2EEncryption
    Restricts XML-API usage to safer clients which support E2E encryption
    $true or $false

  .PARAMETER HvServer
    View API service object of Connect-HVServer cmdlet
  
  .EXAMPLE
      Set-HVGlobalSettings -clientMaxSessionTimePolicy "TIMEOUT_AFTER" -clientMaxSessionTimeMinutes 1200
  
  .OUTPUTS
      None
  
  .NOTES
      Author                      : Roman Kovalev
      Author email                : kovalevomik@gmail.com
      Version                     : 1.0
  
      ===Tested Against Environment====
      Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
      PowerCLI Version            : PowerCLI 13.1
      PowerShell Version          : 5.1
  #>
  [CmdletBinding(
    ConfirmImpact = 'High'
  )]
  
  param(

    [Parameter(Mandatory = $false)]
    [ValidateSet('TIMEOUT_AFTER', 'NEVER')]
    [string]
    $ClientMaxSessionTimePolicy,

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 999999)]
    [int]
    $ClientMaxSessionTimeMinutes,

    [Parameter(Mandatory = $false)]
    [ValidateSet('TIMEOUT_AFTER', 'NEVER')]
    [string]
    $ClientIdleSessionTimeoutPolicy,

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 999999)]
    [int]
    $ClientIdleSessionTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 999999)]
    [int]
    $ClientSessionTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [ValidateSet('DISABLE_AFTER', 'DISABLED', 'ALWAYS_ENABLED')]
    [string]
    $DesktopSSOTimeoutPolicy,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 999999)]
    [int]
    $DesktopSSOTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [ValidateSet('NONE', 'INTERNAL', 'EXTERNAL', 'BOTH')]
    [string]
    $SsoDiscardConnectionType,

    [Parameter(Mandatory = $false)]
    [ValidateSet('DISABLE_AFTER', 'DISABLED', 'ALWAYS_ENABLED')]
    [string]
    $ApplicationSSOTimeoutPolicy,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 999999)]
    [int]
    $ApplicationSSOTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [ValidateRange(10, 4320)]
    [int]
    $ViewAPISessionTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [bool]
    $DisplayPreLoginMessage,

    [Parameter(Mandatory = $false)]
    [string]
    $PreLoginMessage,

    [Parameter(Mandatory = $false)]
    [bool]
    $DisplayWarningBeforeForcedLogoff,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 999999)]
    [int]
    $ForcedLogoffTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [string]
    $ForcedLogoffMessage,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnableServerInSingleUserMode,

    [Parameter(Mandatory = $false)]
    [bool]
    $StoreCALOnBroker,

    [Parameter(Mandatory = $false)]
    [bool]
    $StoreCALOnClient,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnableUIUsernameCaching,

    [Parameter(Mandatory = $false)]
    [ValidateRange(2, 4320)]
    [int]
    $ConsoleSessionTimeoutMinutes,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnableAutomaticStatusUpdates,

    [Parameter(Mandatory = $false)]
    [bool]
    $SendDomainList,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnableCredentialCleanupForHTMLAccess,

    [Parameter(Mandatory = $false)]
    [bool]
    $HideServerInformationInClient,

    [Parameter(Mandatory = $false)]
    [bool]
    $HideDomainListInClient,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnableMultiFactorReAuth,

    [Parameter(Mandatory = $false)]
    [ValidateRange(0, 999999)]
    [int]
    $DisconnectWarningTime,

    [Parameter(Mandatory = $false)]
    [string]
    $DisconnectWarningMessage,

    [Parameter(Mandatory = $false)]
    [string]
    $DisconnectMessage,

    [Parameter(Mandatory = $false)]
    [bool]
    $DisplayPreLoginAdminBanner,

    [Parameter(Mandatory = $false)]
    [string]
    $PreLoginAdminBannerHeader,

    [Parameter(Mandatory = $false)]
    [string]
    $PreLoginAdminBannerMessage,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnforceCsrfProtection,

    [Parameter(Mandatory = $false)]
    [bool]
    $EnforceE2EEncryption,

    [Parameter(Mandatory = $false)]
    [bool]
    $clientFoldersEnabled,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $updates = @()
    if ($ClientMaxSessionTimePolicy) {
      $updates += Get-MapEntry -Key 'generalData.clientMaxSessionTimePolicy' -Value $ClientMaxSessionTimePolicy
      if ($ClientMaxSessionTimePolicy -eq 'TIMEOUT_AFTER') {
        if (-not $clientMaxSessionTimeMinutes) {
          $updates += Get-MapEntry -Key 'generalData.clientMaxSessionTimeMinutes' -Value 600
        }
        if (-not $DisconnectMessage) {
          $updates += Get-MapEntry -Key 'generalData.disconnectMessage' -Value 'Your session has expired. Please re-connect to the portal and restart the session.'
        }
        }
      }
  
      if ($clientMaxSessionTimeMinutes) {
        if ($ClientMaxSessionTimePolicy) {
          if ($ClientMaxSessionTimePolicy -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.clientMaxSessionTimeMinutes' -Value $ClientMaxSessionTimeMinutes
          }
        }
        else {
          $ClientMaxSessionTimePolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.ClientMaxSessionTimePolicy
          if ($ClientMaxSessionTimePolicyOnServer -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.clientMaxSessionTimeMinutes' -Value $ClientMaxSessionTimeMinutes
          }
          else {
            Write-Error 'Could not set ClientMaxSessionTimeMinutes because ClientMaxSessionTimePolicy is set to NEVER on the server'
            break
          }
        }
      }
      
      if ($ClientIdleSessionTimeoutPolicy) {
        $updates += Get-MapEntry -Key 'generalData.clientIdleSessionTimeoutPolicy' -Value $ClientIdleSessionTimeoutPolicy
        if ($ClientIdleSessionTimeoutPolicy -eq 'TIMEOUT_AFTER') {
          if (-not $ClientIdleSessionTimeoutMinutes) {
            $updates += Get-MapEntry -Key 'generalData.clientIdleSessionTimeoutMinutes' -Value 15
          }
        }
      }
      
      if ($ClientIdleSessionTimeoutMinutes) {
        if ($ClientIdleSessionTimeoutPolicy) {
          if ($ClientIdleSessionTimeoutPolicy -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.clientIdleSessionTimeoutMinutes' -Value $ClientIdleSessionTimeoutMinutes
          }
        }
        else {
          $ClientIdleSessionTimeoutPolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.ClientIdleSessionTimeoutPolicy
          if ($ClientIdleSessionTimeoutPolicyOnServer -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.clientIdleSessionTimeoutMinutes' -Value $ClientIdleSessionTimeoutMinutes
          }
          else {
            Write-Error 'Could not set ClientIdleSessionTimeoutMinutes because ClientIdleSessionTimeoutPolicy is set to NEVER on the server'
            break
          }
        }
      }
  
      if ($ClientSessionTimeoutMinutes) {
        $updates += Get-MapEntry -Key 'generalData.clientSessionTimeoutMinutes' -Value $ClientSessionTimeoutMinutes
      }

      if ($DesktopSSOTimeoutPolicy) {
        $updates += Get-MapEntry -Key 'generalData.desktopSSOTimeoutPolicy' -Value $DesktopSSOTimeoutPolicy
        if ($DesktopSSOTimeoutPolicy -eq 'DISABLE_AFTER') {
          if (-not $DesktopSSOTimeoutMinutes) {
            $updates += Get-MapEntry -Key 'generalData.desktopSSOTimeoutMinutes' -Value 15
          }
        }
      }
  
      if ($DesktopSSOTimeoutMinutes) {
        if ($DesktopSSOTimeoutPolicy) {
          if ($DesktopSSOTimeoutPolicy -eq 'DISABLE_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.desktopSSOTimeoutMinutes' -Value $DesktopSSOTimeoutMinutes
          }
        }
        else {
          $DesktopSSOTimeoutPolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DesktopSSOTimeoutPolicy
          if ($DesktopSSOTimeoutPolicyOnServer -eq 'DISABLE_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.desktopSSOTimeoutMinutes' -Value $DesktopSSOTimeoutMinutes
          }
          elseif ($DesktopSSOTimeoutPolicyOnServer -eq 'ALWAYS_ENABLED') {
            Write-Error 'Could not set DesktopSSOTimeoutMinutes because DesktopSSOTimeoutPolicy is set to ALWAYS_ENABLED on the server'
            break
          } 
          else {
            Write-Error 'Could not set DesktopSSOTimeoutMinutes because DesktopSSOTimeoutPolicy is set to DISABLED on the server'
            break
          }
        }
      }

      if ($ssoDiscardConnectionType) {
        $updates += Get-MapEntry -Key 'generalData.ssoDiscardConnectionType' -Value $ssoDiscardConnectionType
      }
    
      if ($ApplicationSSOTimeoutPolicy) {
        $updates += Get-MapEntry -Key 'generalData.applicationSSOTimeoutPolicy' -Value $ApplicationSSOTimeoutPolicy
        if ($ApplicationSSOTimeoutPolicy -eq 'DISABLE_AFTER') {
          if (-not $ApplicationSSOTimeoutMinutes) {
            $updates += Get-MapEntry -Key 'generalData.applicationSSOTimeoutMinutes' -Value 15
          }
        }
      }
  
      if ($ApplicationSSOTimeoutMinutes) {
        if ($ApplicationSSOTimeoutPolicy) {
          if ($ApplicationSSOTimeoutPolicy -eq 'DISABLE_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.applicationSSOTimeoutMinutes' -Value $ApplicationSSOTimeoutMinutes
          }
        }
        else {
          $ApplicationSSOTimeoutPolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.applicationSSOTimeoutPolicy
          if ($ApplicationSSOTimeoutPolicyOnServer -eq 'DISABLE_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.applicationSSOTimeoutMinutes' -Value $ApplicationSSOTimeoutMinutes
          }
          elseif ($ApplicationSSOTimeoutPolicyOnServer -eq 'ALWAYS_ENABLED') {
            Write-Error 'Could not set ApplicationSSOTimeoutMinutes because ApplicationSSOTimeoutPolicy is set to ALWAYS_ENABLED on the server'
            break
          } 
          else {
            Write-Error 'Could not set ApplicationSSOTimeoutMinutes because ApplicationSSOTimeoutPolicy is set to DISABLED on the server'
            break
          }
        }
      }
  
      if ($ViewAPISessionTimeoutMinutes) {
        $updates += Get-MapEntry -Key 'generalData.viewAPISessionTimeoutMinutes' -Value $ViewAPISessionTimeoutMinutes
      }
  
      if ($PSBoundParameters.ContainsKey('DisplayPreLoginMessage')) {
        $updates += Get-MapEntry -Key 'generalData.displayPreLoginMessage' -Value $DisplayPreLoginMessage
      }
  
      if ($PreLoginMessage) {
        if ($PSBoundParameters.ContainsKey('DisplayPreLoginMessage')) {
          if ($DisplayPreLoginMessage) {
            $updates += Get-MapEntry -Key 'generalData.preLoginMessage' -Value $PreLoginMessage
          }
        }
        else {
          $DisplayPreLoginMessageOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisplayPreLoginMessage
          if ($DisplayPreLoginMessageOnServer) {
            $updates += Get-MapEntry -Key 'generalData.preLoginMessage' -Value $PreLoginMessage
          }
          else {
            Write-Error 'Could not set PreLoginMessage because DisplayPreLoginMessage is set to $false on the server'
            break
          }
        }
      }
  
      if ($PSBoundParameters.ContainsKey('DisplayWarningBeforeForcedLogoff')) {
        $updates += Get-MapEntry -Key 'generalData.displayWarningBeforeForcedLogoff' -Value $DisplayWarningBeforeForcedLogoff
        if ($DisplayWarningBeforeForcedLogoff) {
          if (-not $ForcedLogoffTimeoutMinutes) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffTimeoutMinutes' -Value 5
          }
          if (-not $ForcedLogoffMessage) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffMessage' -Value 'Your desktop is scheduled for an important update and will shut down in 5 minutes. Please save any unsaved work now.'
          }
        }
      }
  
      if ($ForcedLogoffTimeoutMinutes) {
        if ($PSBoundParameters.ContainsKey('DisplayWarningBeforeForcedLogoff')) {
          if ($DisplayWarningBeforeForcedLogoff) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffTimeoutMinutes' -Value $ForcedLogoffTimeoutMinutes
          }
        }
        else {
          $DisplayWarningBeforeForcedLogoffOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisplayWarningBeforeForcedLogoff
          if ($DisplayWarningBeforeForcedLogoffOnServer) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffTimeoutMinutes' -Value $ForcedLogoffTimeoutMinutes
          }
          else {
            Write-Error 'Could not set ForcedLogoffTimeoutMinutes because DisplayWarningBeforeForcedLogoff is set to $false on the server'
            break
          }
        }
      }
  
      if ($ForcedLogoffMessage) {
        if ($PSBoundParameters.ContainsKey('DisplayWarningBeforeForcedLogoff')) {
          if ($DisplayWarningBeforeForcedLogoff) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffMessage' -Value $ForcedLogoffMessage
          }
        }
        else {
          $DisplayWarningBeforeForcedLogoffOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisplayWarningBeforeForcedLogoff
          if ($DisplayWarningBeforeForcedLogoffOnServer) {
            $updates += Get-MapEntry -Key 'generalData.forcedLogoffMessage' -Value $ForcedLogoffMessage
          }
          else {
            Write-Error 'Could not set ForcedLogoffMessage because DisplayWarningBeforeForcedLogoff is set to $false on the server'
            break
          }
        }
      }
  
      if ($PSBoundParameters.ContainsKey('EnableServerInSingleUserMode')) {
        $updates += Get-MapEntry -Key 'generalData.enableServerInSingleUserMode' -Value $EnableServerInSingleUserMode
      }

      if ($PSBoundParameters.ContainsKey('StoreCALOnBroker')) {
        $updates += Get-MapEntry -Key 'generalData.storeCALOnBroker' -Value $StoreCALOnBroker
      }

      if ($PSBoundParameters.ContainsKey('StoreCALOnClient')) {
        $updates += Get-MapEntry -Key 'generalData.storeCALOnClient' -Value $StoreCALOnClient
      }

      if ($PSBoundParameters.ContainsKey('EnableUIUsernameCaching')) {
        $updates += Get-MapEntry -Key 'generalData.enableUIUsernameCaching' -Value $EnableUIUsernameCaching
      }

      if ($ConsoleSessionTimeoutMinutes) {
        $updates += Get-MapEntry -Key 'generalData.consoleSessionTimeoutMinutes' -Value $ConsoleSessionTimeoutMinutes
      }

      if ($PSBoundParameters.ContainsKey('EnableAutomaticStatusUpdates')) {
        $updates += Get-MapEntry -Key 'generalData.enableAutomaticStatusUpdates' -Value $EnableAutomaticStatusUpdates
      }

      if ($PSBoundParameters.ContainsKey('SendDomainList')) {
        $updates += Get-MapEntry -Key 'generalData.sendDomainList' -Value $SendDomainList
      }

      if ($PSBoundParameters.ContainsKey('EnableCredentialCleanupForHTMLAccess')) {
        $updates += Get-MapEntry -Key 'generalData.enableCredentialCleanupForHTMLAccess' -Value $EnableCredentialCleanupForHTMLAccess
      }

      if ($PSBoundParameters.ContainsKey('HideServerInformationInClient')) {
        $updates += Get-MapEntry -Key 'generalData.hideServerInformationInClient' -Value $HideServerInformationInClient
      }

      if ($PSBoundParameters.ContainsKey('HideDomainListInClient')) {
        $updates += Get-MapEntry -Key 'generalData.hideDomainListInClient' -Value $HideDomainListInClient
      }

      if ($PSBoundParameters.ContainsKey('EnableMultiFactorReAuth')) {
        $updates += Get-MapEntry -Key 'generalData.enableMultiFactorReAuth' -Value $EnableMultiFactorReAuth
      }
  
      if ($PSBoundParameters.ContainsKey('DisconnectWarningTime')) {
        if ($ClientMaxSessionTimePolicy) {
          if ($ClientMaxSessionTimePolicy -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.disconnectWarningTime' -Value $DisconnectWarningTime
            if ($DisconnectWarningTime -gt 0) {
              if (-not $DisconnectWarningMessage) {
                $updates += Get-MapEntry -Key 'generalData.disconnectWarningMessage' -Value 'Your virtual session is going to be logged off. Please save your work.'
              }
            }
          }
        }
        else {
          $ClientMaxSessionTimePolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.ClientMaxSessionTimePolicy
          if ($ClientMaxSessionTimePolicyOnServer -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.disconnectWarningTime' -Value $DisconnectWarningTime
            if ($DisconnectWarningTime -gt 0) {
              if (-not $DisconnectWarningMessage) {
                $updates += Get-MapEntry -Key 'generalData.disconnectWarningMessage' -Value 'Your virtual session is going to be logged off. Please save your work.'
              }
            }
          }
          else {
            Write-Error 'Could not set DisconnectWarningTime because ClientMaxSessionTimePolicy is set to NEVER on the server'
            break
          }
        }
      }
  
      if ($DisconnectWarningMessage) {
        if ($DisconnectWarningTime -gt 0) {
          $updates += Get-MapEntry -Key 'generalData.disconnectWarningMessage' -Value $DisconnectWarningMessage
        }
        else {
          $DisconnectWarningTimeOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisconnectWarningTime
          if ($DisconnectWarningTimeOnServer -gt 0) {
            $updates += Get-MapEntry -Key 'generalData.disconnectWarningMessage' -Value $DisconnectWarningMessage
          }
          else {
            Write-Error 'Could not set DisconnectWarningMessage because DisconnectWarningTime is set to ZERO on the server'
            break
          }
        }
      }
  
      if ($DisconnectMessage) {
        if ($ClientMaxSessionTimePolicy) {
          if ($ClientMaxSessionTimePolicy -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.disconnectMessage' -Value $DisconnectMessage
          }
        }
        else {
          $ClientMaxSessionTimePolicyOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.ClientMaxSessionTimePolicy
          if ($ClientMaxSessionTimePolicyOnServer -eq 'TIMEOUT_AFTER') {
            $updates += Get-MapEntry -Key 'generalData.disconnectMessage' -Value $DisconnectMessage
          }
          else {
            Write-Error 'Could not set DisconnectMessage because ClientMaxSessionTimePolicy is set to NEVER on the server'
            break
          }
        }
      }
  
      if ($PSBoundParameters.ContainsKey('DisplayPreLoginAdminBanner')) {
        $updates += Get-MapEntry -Key 'generalData.displayPreLoginAdminBanner' -Value $DisplayPreLoginAdminBanner
        if ($DisplayPreLoginAdminBanner) {
          if (-not $PreLoginAdminBannerHeader) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerHeader' -Value 'Attention'
          }
          if (-not $PreLoginAdminBannerMessage) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerMessage' -Value 'On proceeding, you agree that you fully comply with the laws of this organisation.'
          }
        }
      }
  
      if ($PreLoginAdminBannerHeader) {
        if ($PSBoundParameters.ContainsKey('DisplayPreLoginAdminBanner')) {
          if ($DisplayPreLoginAdminBanner) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerHeader' -Value $PreLoginAdminBannerHeader
          }
        }
        else {
          $DisplayPreLoginAdminBannerOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisplayPreLoginAdminBanner
          if ($DisplayPreLoginAdminBannerOnServer -gt 0) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerHeader' -Value $PreLoginAdminBannerHeader
          }
          else {
            Write-Error 'Could not set PreLoginAdminBannerHeader because DisplayPreLoginAdminBanner is set to $false on the server'
            break
          }
        }
      }
  
      if ($PreLoginAdminBannerMessage) {
        if ($PSBoundParameters.ContainsKey('DisplayPreLoginAdminBanner')) {
          if ($DisplayPreLoginAdminBanner) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerMessage' -Value $PreLoginAdminBannerMessage
          }
        }
        else {
          $DisplayPreLoginAdminBannerOnServer = $hvServices.GlobalSettings.GlobalSettings_Get().GeneralData.DisplayPreLoginAdminBanner
          if ($DisplayPreLoginAdminBannerOnServer -gt 0) {
            $updates += Get-MapEntry -Key 'generalData.preLoginAdminBannerMessage' -Value $PreLoginAdminBannerMessage
          }
          else {
            Write-Error 'Could not set PreLoginAdminBannerMessage because DisplayPreLoginAdminBanner is set to $false on the server'
            break
          }
        }
      }
  
      if ($PSBoundParameters.ContainsKey('EnforceCsrfProtection')) {
        $updates += Get-MapEntry -Key 'generalData.enforceCsrfProtection' -Value $EnforceCsrfProtection
      }

      if ($PSBoundParameters.ContainsKey('EnforceE2EEncryption')) {
        $updates += Get-MapEntry -Key 'generalData.enforceE2EEncryption' -Value $EnforceE2EEncryption
      }

      if ($PSBoundParameters.ContainsKey('ClientlientFoldersEnabled')) {
        $updates += Get-MapEntry -Key 'generalData.clientFoldersEnabled' -Value $ClientlientFoldersEnabled
      }

      if ($updates) {
        $hvServices.GlobalSettings.GlobalSettings_Update($updates)
      }
    }
  
    end {
      [System.gc]::collect()
    }
}

Function Set-HVGlobalPolicies {
  <#
  .Synopsis
    Sets Global Policies for Horizon Connection Server

  .DESCRIPTION
    Sets Global Policies for Horizon Connection Server

  .PARAMETER AllowMultimediaRedirection
    Determines whether MMR is enabled for client systems
    Valid values are 'Allow', 'Deny', 'Inherit'

  .PARAMETER AllowUSBAccess
    Determines whether machines can use USB devices connected to the client system.
    Valid values are 'Allow', 'Deny', 'Inherit'

  .PARAMETER AllowRemoteMode
    Determines whether users can connect to and use machines running on vCenter Server instances
    Valid values are 'Allow', 'Deny', 'Inherit'

  .PARAMETER AllowPCoIPHardwareAcceleration
    Determines whether to enable hardware acceleration of the PCoIP display protocol
    If set to 'Allow' then PCoIPHardwareAccelerationPriority must be set as well

  .PARAMETER PCoIPHardwareAccelerationPriority
    Determines priority for hardware acceleration. Ignored if PCoIP hardware acceleration is not allowed
    Valid values are 'Lowest', 'Lower', 'Medium', 'Higher', 'Highest'


  .PARAMETER HvServer
    Reference to Horizon Connection Server to query the virtual machines from. If the value is not passed or null then
    first element from global:DefaultHVServers would be considered in-place of hvServer

  .EXAMPLE

  .NOTES
    Author                      : Roman Kovalev
    Author email                : kovalevomik@gmail.com
    Version                     : 1.0

    ===Tested Against Environment====
    Horizon Connection Server Version : 2212 (8.8) - 2609.1 (8.20)
    PowerCLI Version            : PowerCLI 13.1
    PowerShell Version          : 5.1
  #>
  
  [CmdletBinding(
    SupportsShouldProcess = $false,
    ConfirmImpact = 'High'
  )]
  
  param(
    [Parameter(Mandatory = $false)]
    [ValidateSet('Allow','Deny','Inherit')]
    [string]
    $AllowMultimediaRedirection,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Allow','Deny','Inherit')]
    [string]
    $AllowUSBAccess,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Allow','Deny','Inherit')]
    [string]
    $AllowRemoteMode,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Allow','Deny','Inherit')]
    [string]
    $AllowPCoIPHardwareAcceleration,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Lowest','Lower','Medium','Higher','Highest')]
    [string]
    $PCoIPHardwareAccelerationPriority,

    [Parameter(Mandatory = $false)]
    $HvServer = $null
  )
  
  
  begin {
    $hvServices = Get-ViewAPIService -hvServer $hvServer
    if ($null -eq $hvServices) {
      Write-Error "Could not retrieve ViewApi services from connection object"
      break
    }
  }
  
  process {
    $updates = @()
    
    if ($AllowMultimediaRedirection) {
      $updates += Get-MapEntry -Key 'allowMultimediaRedirection' -Value $AllowMultimediaRedirection
    }
    
    if ($AllowUSBAccess) {
      $updates += Get-MapEntry -Key 'allowUSBAccess' -Value $AllowUSBAccess
    }

    if ($AllowRemoteMode) {
      $updates += Get-MapEntry -Key 'allowRemoteMode' -Value $AllowRemoteMode
    }

    if ($AllowPCoIPHardwareAcceleration) {
      $updates += Get-MapEntry -Key 'allowPCoIPHardwareAcceleration' -Value $AllowPCoIPHardwareAcceleration
      if ($AllowPCoIPHardwareAcceleration -eq 'Allow') {
        if ($PCoIPHardwareAccelerationPriority) {
          $updates += Get-MapEntry -Key 'pcoipHardwareAccelerationPriority' -Value $PCoIPHardwareAccelerationPriority
        }
        else {
          Write-Error "pcoipHardwareAccelerationPriority property required if allowPCoIPHardwareAcceleration set to 'Allow'"
          break
        }
      }
    }

    if ($updates) {
      $hvServices.Policies.Policies_Update($null, $null, $updates)
    }
  }
  
  end {
    [System.gc]::collect()
  }
}

#endregion

# Object related
Export-ModuleMember -Function Get-HVADDomainInfo, Get-HVUserOrGroupSummary, Get-HVRoleInfo, Get-HVAccessGroupInfo, New-HVPermisson
# Desktop Pool related
Export-ModuleMember -Function Get-HVMachineToPushImage, Set-HVPoolGIVM
# Session related
Export-ModuleMember -Function Send-HVSessionMessage, Disconnect-HVSession
# Event Database related
Export-ModuleMember -Function Set-HVEventDatabase, Set-HVEventSettings, Set-HVFileLog
# vCenter Server related
Export-ModuleMember -Function New-HVvCenterServer, Remove-HVvCenterServer
# Domain related
Export-ModuleMember -Function New-HVDomainAccount, Remove-HVDomainAccount
# Global Settings related
Export-ModuleMember -Function Set-HVGlobalSettingsGeneral
# Policies related
Export-ModuleMember -Function Set-HVGlobalPolicies
# Other
Export-ModuleMember -Function Set-HVCEIP
