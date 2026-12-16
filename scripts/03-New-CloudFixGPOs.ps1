<#
.SYNOPSIS
    Episode 2: creates the CloudFix Group Policy Objects as code.
.DESCRIPTION
    Creates and links:
      - USR-Restrictions-Staff  (Finance, HR, Sales; not IT): no Control Panel, no USB writes
      - CMP-Security-Baseline   (Computers): firewall on, SMBv1 off, LLMNR off, logon banner
      - FGPP-Admins             (Domain Admins): 10-character minimum password
    USR-Desktop-Lock and USR-Drive-Mappings are built by hand in the video (GPMC).
    Safe to run again: existing GPOs, links and the FGPP are reused, not duplicated.
.NOTES
    Test lab only. Run on a domain controller in PowerShell as administrator.
#>
Import-Module GroupPolicy
Import-Module ActiveDirectory

$root  = (Get-ADDomain).DistinguishedName
$users = "OU=Users,OU=_CloudFix,$root"
$comps = "OU=Computers,OU=_CloudFix,$root"

function Get-OrNewGPO([string]$Name, [string]$Comment = '') {
    $gpo = Get-GPO -Name $Name -ErrorAction SilentlyContinue
    if (-not $gpo) { $gpo = New-GPO -Name $Name -Comment $Comment; Write-Host "Created GPO $Name" }
    else           { Write-Host "GPO $Name already exists, updating settings" }
    return $gpo
}

function Add-GPLinkOnce([string]$Name, [string]$Target) {
    $linked = (Get-GPInheritance -Target $Target).GpoLinks | Where-Object DisplayName -eq $Name
    if (-not $linked) { New-GPLink -Name $Name -Target $Target | Out-Null; Write-Host "  linked to $Target" }
}

# Restrictions for non-IT staff
$g = Get-OrNewGPO 'USR-Restrictions-Staff' 'No Control Panel or USB writes for non-IT staff'
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' -ValueName NoControlPanel -Type DWord -Value 1 | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKCU\Software\Policies\Microsoft\Windows\RemovableStorageDevices\{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}' -ValueName Deny_Write -Type DWord -Value 1 | Out-Null
foreach ($ou in 'Finance','HR','Sales') { Add-GPLinkOnce $g.DisplayName "OU=$ou,$users" }

# Computer security baseline
$g = Get-OrNewGPO 'CMP-Security-Baseline' 'Firewall, SMBv1, LLMNR, logon banner'
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -ValueName SMB1 -Type DWord -Value 0 | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKLM\Software\Policies\Microsoft\Windows NT\DNSClient' -ValueName EnableMulticast -Type DWord -Value 0 | Out-Null
foreach ($p in 'DomainProfile','PrivateProfile','PublicProfile') {
    Set-GPRegistryValue -Name $g.DisplayName -Key "HKLM\Software\Policies\Microsoft\WindowsFirewall\$p" -ValueName EnableFirewall -Type DWord -Value 1 | Out-Null
}
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ValueName legalnoticecaption -Type String -Value 'CloudFix Tech' | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ValueName legalnoticetext -Type String -Value 'Authorised use only. Activity may be monitored.' | Out-Null
Add-GPLinkOnce $g.DisplayName $comps

# Fine-grained password policy for admins (lab values)
if (-not (Get-ADFineGrainedPasswordPolicy -Filter "Name -eq 'FGPP-Admins'")) {
    New-ADFineGrainedPasswordPolicy -Name 'FGPP-Admins' -Precedence 10 -MinPasswordLength 10 -LockoutThreshold 10 `
        -LockoutDuration '00:05:00' -LockoutObservationWindow '00:05:00' -ComplexityEnabled $true `
        -PasswordHistoryCount 24 -MaxPasswordAge '180.00:00:00'
    Write-Host 'Created FGPP-Admins'
}
Add-ADFineGrainedPasswordPolicySubject 'FGPP-Admins' -Subjects 'Domain Admins'

Write-Host "`nDone. Refresh Group Policy Management (F5) to see the GPOs and links."
