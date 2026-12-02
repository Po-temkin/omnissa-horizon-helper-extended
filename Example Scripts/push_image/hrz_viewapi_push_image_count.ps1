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

# Clean variables
$hvServer = $null
$hvServices = $null
$ServerName = $null
$Machines = $null
$MachinesData = $null

# Define vars
$Spacer = '----------'
$InputColor = 'Magenta'
$OutputColor = 'Cyan'


$HVServers | Format-Table | Out-Host

Write-Host 'Enter Horizon Connection Server name from the list above:' -ForegroundColor $InputColor
$ServerName = Read-Host
Write-Host 'Enter credentials suitable for the selected server:' -ForegroundColor $InputColor
$Credential = Get-Credential -Message ' '

$hvServer = Connect-HVServer -Server $ServerName -Credential $Credential
if (-not $hvServer) {
    break
}

$hvServices = $hvServer.ExtensionData

$Machines = @()
foreach ($Item in $PoolSpecs) {
    $Mask = $Item.Mask
    Write-Host "Using $Mask filter..." -ForegroundColor $OutputColor
    $Temp = Get-HVMachineToPushImage -Mask $Mask
    Write-Host "Found '$($Temp.Count)'" -ForegroundColor $OutputColor
    $Machines += $Temp
}

Write-Host "Found $($Machines.Count) machines with 'PUSH_IMAGE' status" -ForegroundColor $OutputColor
Disconnect-HVServer -Server * -Confirm:$false