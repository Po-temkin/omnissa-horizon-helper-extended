# Required Omnissa.VimAutomation.HorizonView
# Required Omnissa.Horizon.Helper.Extended

Import-Module 'Omnissa.Horizon.Helper' -DisableNameChecking -Force
Import-Module (Join-Path $PSScriptRoot '..\..\Omnissa.Horizon.Helper.Extended') -DisableNameChecking -Force
$Path = Join-Path $PSScriptRoot 'hrz_push_image.json'

$Config = Get-Content $Path | ConvertFrom-Json
$Config.PSObject.Properties | ForEach-Object {
    Set-Variable -Name $_.Name -Value $_.Value -Scope Global
}

if (-not $PoolSpecs) {
    Write-Error "PoolSpecs is empty or missing in '$Path'"
    return
}

# Clean vars
$hvServer = $null
$hvServices = $null
$ServerName = $null
$PoolList = $null

# Define vars static
$Spacer = '----------'
$InputColor = 'Magenta'
$OutputColor = 'Cyan'

$HVServers | Format-Table | Out-Host

# Prompt for user input
Write-Host 'Enter Horizon Connection Server name from the list above:' -ForegroundColor $InputColor
$ServerName = Read-Host
Write-Host 'Enter credentials suitable for the selected server:' -ForegroundColor $InputColor
$Credential = Get-Credential -Message ' '

# Connect to Horizon Connection Server
$hvServer = Connect-HVServer -Server $ServerName -Credential $Credential
if (-not $hvServer) {
    break
}

$hvServices = $hvServer.ExtensionData
Write-Host 'The list of pools available presented below:' -ForegroundColor $OutputColor
Write-Host $Spacer
(Get-HVPool).Base.Name -join ','
Write-Host $Spacer
Write-Host 'Enter pool list separated by comma, use list above:' -ForegroundColor $InputColor
$PoolList = Read-Host
$PoolListArray = @($PoolList.Split(',') | ForEach-Object { $_.Trim('\','/',' ') } | Where-Object { $_ })
$Prefix = $PoolListArray | ForEach-Object { ($_ -split '-')[0..1] -join '-' } | Select-Object -Unique
if ($Prefix.Count -ne 1) {
    Write-Error "Expected a single GIVM prefix but found $($Prefix.Count): $($Prefix -join ',')"
    return
}
$PrefixFull = $Prefix + $GIVMs.Postfix
Write-Host "GIVM list found using '$PrefixFull' as name prefix:"
$vcIds = $hvServices.VirtualCenter.VirtualCenter_List().Id
$BaseImages = @()
foreach ($Item in $vcIds) {
    $BaseImagesTemp = $hvServices.BaseImageVm.BaseImageVm_List($Item, $null) | Where-Object { ($_.IncompatibleReasons.NoSnapshots -eq $false) -and ($_.Name -like "$PrefixFull*") }
    $BaseImages += $BaseImagesTemp
}
if ($BaseImages) {
    Write-Host $Spacer
    $BaseImages.Name
    Write-Host $Spacer
    Write-Host 'Enter GIVM name to push, use list above:' -ForegroundColor $InputColor
    $GIVMName = Read-Host
}
else {
    Write-Error 'No suitable GIVM found'
    return
}
$BaseImageId = ($BaseImages | Where-Object { $_.Name -eq $GIVMName }).Id
if ($BaseImageId) {
    Write-Host 'The list of snapshots available presented below:' -ForegroundColor $OutputColor
    Write-Host $Spacer
    $hvServices.BaseImageSnapshot.BaseImageSnapshot_List($BaseImageId).Name
    Write-Host $Spacer
    Write-Host 'Enter GIVM Snap name, use list above:' -ForegroundColor $InputColor
    $SnapName = Read-Host
}
else {
    Write-Error 'No snapshots found'
    return
}
foreach ($Item in $PoolListArray) {
    $Compute = @($PoolSpecs | Where-Object { $Item -like "*$($_.Mask)*" })
    if ($Compute.Count -eq 0) {
        Write-Warning "Pool '$Item' does not match any PoolSpecs mask. Skipping"
        continue
    }
    if ($Compute.Count -gt 1) {
        Write-Warning "Pool '$Item' matches several PoolSpecs masks: $($Compute.Mask -join ', '). Each pool must match exactly one mask. Skipping"
        continue
    }
    Set-HVPoolGIVM -PoolName $Item -GIVMName $GIVMName -SnapName $SnapName -NumCPU $Compute[0].NumCPU -CPS $Compute[0].CPS -RamMB $Compute[0].RamMB
}
Disconnect-HVServer -Server * -Confirm:$false