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
$Machines = $null
$MachinesData = $null

# Define vars static
$Spacer = '----------'
$InputColor = 'Magenta'
$OutputColor = 'Cyan'


$HVServers | Format-Table | Out-Host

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

Write-Host "Using '$($hvServer.Name)'"
$Machines = @()
foreach ($Item in $PoolSpecs) {
    $Machines += Get-HVMachineToPushImage -Mask $Item.Mask
}
if ($Machines) {
    Write-Host "Found $($Machines.Count) machines with 'PUSH_IMAGE' status"
    #Write-Host "Machine names are: '$($Machines.Data.Name -join ', ')'"
}

$MachinesData = $Machines | Select-Object -Property @{ Name='Name'; Expression={ $_.Data.Name }}, @{ Name='SessionID'; Expression={ $_.SessionData.Id }}, @{ Name='UserName'; Expression={ $_.SessionData.UserName }}  
if ($MachinesData) {
    $Answer = Read-Host -Prompt "Do you want to continue? (Y/N)"
    if ($Answer -eq 'Y') {
        $LogOff = 0
        $Skip = 0
        foreach ($Machine in $MachinesData) {
            if (-not $Machine.SessionID) {
                $Skip++
                continue
            }
            try {
                Disconnect-HVSession -SessionID $Machine.SessionID -ErrorAction Stop
                Write-Host "The session of user '$($Machine.UserName)' on machine '$($Machine.Name)' was logged off"
                $LogOff++
            }
            catch {
                $Reason = if ($_.Exception.Message -match 'CauseString\s*:\s*(\S+)') { ($Matches[1] -split '\.')[-1] } else { $_.Exception.GetType().Name }
                Write-Warning "Session of '$($Machine.UserName)' on '$($Machine.Name)' was not logged off: $Reason"
                $Skip++
            }
        }
        Write-Host "$LogOff sessions were logged off. $Skip machines were skipped"
    }
}
Disconnect-HVServer -Server * -Confirm:$false