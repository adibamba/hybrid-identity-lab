<#
.SYNOPSIS
  Creates the HYB-Intune-AutoEnroll GPO and links it to the Workstations OU (Episode 4).

.DESCRIPTION
  Sets the same registry values as the policy
  "Enable automatic MDM enrollment using default Microsoft Entra credentials":
    HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\MDM
      AutoEnrollMDM        = 1  (enabled)
      UseAADCredentialType = 1  (1 = User Credential, 2 = Device Credential)

  Safe to run more than once: it reuses the GPO and the link if they already exist.
  The device must already be hybrid joined to Microsoft Entra ID, or enrolment
  fails with Event 76 (see docs/ep4-intune-enrolment.md).

.NOTES
  Run on the domain controller, in PowerShell as administrator. Test lab only.
#>
[CmdletBinding()]
param(
    [string]$GpoName   = 'HYB-Intune-AutoEnroll',
    [string]$TargetOU  = "OU=Workstations,OU=Computers,OU=_CloudFix,$((Get-ADDomain).DistinguishedName)",
    [ValidateSet('User','Device')]
    [string]$Credential = 'User'
)

Import-Module GroupPolicy -ErrorAction Stop

$gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
if (-not $gpo) {
    $gpo = New-GPO -Name $GpoName -Comment 'Auto-enrol hybrid joined Windows devices into Intune (Episode 4)'
    Write-Host "Created GPO $GpoName"
} else {
    Write-Host "GPO $GpoName already exists"
}

$key = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\MDM'
Set-GPRegistryValue -Name $GpoName -Key $key -ValueName 'AutoEnrollMDM'        -Type DWord -Value 1 | Out-Null
Set-GPRegistryValue -Name $GpoName -Key $key -ValueName 'UseAADCredentialType' -Type DWord -Value ([int]($Credential -eq 'Device') + 1) | Out-Null
Write-Host "Auto-enrolment enabled with $Credential Credential"

# User settings are not needed: computer settings only
$gpo.GpoStatus = 'UserSettingsDisabled'

$linked = (Get-GPInheritance -Target $TargetOU).GpoLinks | Where-Object DisplayName -eq $GpoName
if (-not $linked) {
    New-GPLink -Name $GpoName -Target $TargetOU -LinkEnabled Yes | Out-Null
    Write-Host "Linked to $TargetOU"
} else {
    Write-Host "Already linked to $TargetOU"
}

Get-GPRegistryValue -Name $GpoName -Key $key | Select-Object ValueName, Value
