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
$Sessions = $null
$MachinesData = $null

# Define vars static
$Spacer = '----------'
$InputColor = 'Magenta'
$OutputColor = 'Cyan'
$SessionState = 'DISCONNECTED'

$HVServers | Format-Table | Out-Host

Write-Host 'Enter Horizon Connection Server name from the list above:' -ForegroundColor $InputColor
$ServerName = Read-Host
Write-Host 'Enter credentials suitable for the selected server:' -ForegroundColor $InputColor
$Credential = Get-Credential -Message ' '
Write-Host 'Enter session threshold in hours:' -ForegroundColor $InputColor
$ThresholdHours = Read-Host 
$Date = Get-Date

# Connect to Horizon Connection Server
$hvServer = Connect-HVServer -Server $ServerName -Credential $Credential
if (-not $hvServer) {
    break
}

$hvServices = $hvServer.ExtensionData

$Machines = @()
foreach ($Item in $PoolSpecs) {
    $Mask = $Item.Mask
    $Temp = Get-HVMachineToPushImage -Mask $Mask
    $Machines += $Temp
}
if ($Machines) {
    Write-Host "Found $($Machines.Count) machines with 'PUSH_IMAGE' status" -ForegroundColor $OutputColor
    $SessionsTemp = Get-HVGlobalSession | Where-Object { ($_.SessionData.SessionState -eq $SessionState) -and ($null -ne $_.SessionData.DisconnectTime) }
    $SessionsNoDate = Get-HVGlobalSession | Where-Object { ($_.SessionData.SessionState -eq $SessionState) -and ($null -eq $_.SessionData.DisconnectTime) }
    if ($SessionsNoDate) {
        Write-Host 'Found session with $null -eq DisconnectTime. Ivestigate them using $SessionsNoDate'
    }
    $Sessions = $SessionsTemp | Where-Object { (($Date - $_.SessionData.DisconnectTime).TotalHours) -ge $ThresholdHours }
    Write-Host "Found $($Sessions.Count) older than $ThresholdHours hours" -ForegroundColor $OutputColor
    $MachinesData = $Machines | Select-Object -Property @{ Name='Name'; Expression={ $_.Data.Name }}, @{ Name='SessionID'; Expression={ $_.SessionData.Id }}, @{ Name='UserName'; Expression={ $_.SessionData.UserName }}
    $MachinesToLogOff = @()
    foreach ($Item in $MachinesData) {
        if ($Item.SessionID.Id -in $Sessions.Id.Id) {
            $MachinesToLogOff += $Item
        }
    }
    Write-Host "Correlated $($MachinesToLogOff.Count) to be logged off" -ForegroundColor $OutputColor
    $LogOff = 0
    $Skip = 0
    if ($MachinesToLogOff) {
        $Answer = Read-Host -Prompt "Do you want to continue? (Y/N)"
        if ($Answer -eq 'Y') {
            foreach ($Machine in $MachinesToLogOff) {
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
            Write-Host "$LogOff sessions were logged off. $Skip sessions were skipped" -ForegroundColor $OutputColor
        }
    }
}

Disconnect-HVServer -Server * -Confirm:$false