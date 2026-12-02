# Attention 
# UTF-8 with BOM encoding is required for non-english messages
# Required Omnissa.VimAutomation.HorizonView
# Required Omnissa.Horizon.Helper.Extended

Import-Module 'Omnissa.Horizon.Helper' -DisableNameChecking -Force
Import-Module (Join-Path $PSScriptRoot '..\..\Omnissa.Horizon.Helper.Extended') -DisableNameChecking -Force
$Path = Join-Path $PSScriptRoot 'hrz_push_image.json'

$Config = Get-Content $Path -Raw -Encoding UTF8 | ConvertFrom-Json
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
$Date = $null
$Time = $null
$Machines = $null
$MachinesData = $null
$Send = $null
$Skip = $null

# Define vars static
$Spacer = '----------'
$InputColor = 'Magenta'
$OutputColor = 'Cyan'
$Type = 'WARNING'


Write-Host 'Enter date to use in message:' -ForegroundColor $InputColor
$Date = Read-Host
Write-Host 'Enter time to use in message [optional]:' -ForegroundColor $InputColor
$Time = Read-Host

if (-not $Date) {
    $Date = Get-Date -Format 'dd.MM.yyyy'
}
if (-not $Time) {
    $Time = '22:00'
}
$DateFull = "$Date $Time"

$Messages = @($Messages | ForEach-Object { $_.Replace('{DateFull}', $DateFull) })

foreach ($Item in $Messages) {
    $OIndex = $Messages.IndexOf($Item)
    $Option = "[$OIndex] $Item"
    Write-Host $Spacer
    Write-Host $Option
}
Write-Host 'Enter Message index:' -ForegroundColor $InputColor
$MessageIndex = Read-Host
$Message = $Messages[$MessageIndex]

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
    $Machines += Get-HVMachineToPushImage -Mask $Item.Mask
}
Write-Host "Found $($Machines.Count) machines with 'PUSH_IMAGE' status" -ForegroundColor $OutputColor
Write-Host "The message below will be sent to the users:" -ForegroundColor $OutputColor
Write-Host "$Message"
$MachinesData = $Machines | Select-Object -Property @{ Name='Name'; Expression={ $_.Data.Name }}, @{ Name='SessionID'; Expression={ $_.SessionData.Id }}, @{ Name='UserName'; Expression={ $_.SessionData.UserName }}
$Send = 0
$Skip = 0
if ($MachinesData) {
    $Answer = Read-Host -Prompt "Do you want to continue? (Y/N)"
    if ($Answer -eq 'Y') {
        foreach ($Machine in $MachinesData) {
            if (-not $Machine.SessionID) {
                $Skip++
                continue
            }
            try {
                Send-HVSessionMessage -SessionID $Machine.SessionID -Type $Type -Message $Message -ErrorAction Stop
                Write-Host "Message was sent to '$($Machine.UserName)' on machine '$($Machine.Name)'"
                $Send++
            }
            catch {
                $Reason = if ($_.Exception.Message -match 'CauseString\s*:\s*(\S+)') { ($Matches[1] -split '\.')[-1] } else { $_.Exception.GetType().Name }
                Write-Warning "Message to '$($Machine.UserName)' on '$($Machine.Name)' was not sent: $Reason"
                $Skip++
            }
        }
        Write-Host "Messages were sent to $Send users. $Skip machines were skipped" -ForegroundColor $OutputColor
    }
}
Disconnect-HVServer -Server * -Confirm:$false