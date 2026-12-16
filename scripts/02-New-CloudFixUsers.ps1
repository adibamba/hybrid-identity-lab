<#
.SYNOPSIS
    Creates CloudFix Tech security groups and users from a CSV file.

.DESCRIPTION
    Creates global groups per department (GG-) and domain local groups for
    file shares (DL-), nests them following the AGDLP model, then creates one
    user per CSV row in the matching department OU with a random temporary
    password that must be changed at first sign-in.
    Idempotent: existing groups and users are skipped, so new hires are added
    by appending a row to the CSV and running the script again.

.PARAMETER CsvPath
    Path to the users CSV (FirstName,LastName,Department,Title,Office).

.NOTES
    Lab only. Run 01-New-CloudFixOUs.ps1 first.
    Temporary passwords are written to temp-passwords.csv on the Desktop:
    never commit that file.
    Part of the CloudFix Hybrid Identity Lab, Episode 1.
#>
param([string]$CsvPath = "$PSScriptRoot\..\data\users.csv")
if (-not (Test-Path $CsvPath)) { throw "CSV not found: $CsvPath. Create it first." }

$domain    = Get-ADDomain
$root      = $domain.DistinguishedName
$upnSuffix = $domain.DNSRoot        # changed to the routable suffix before syncing to Entra ID

# Security groups (AGDLP: Accounts -> Global groups -> Domain Local groups -> Permissions)
$groupsOU = "OU=Security,OU=Groups,OU=_CloudFix,$root"
$globals  = 'GG-Finance-Users','GG-HR-Users','GG-IT-Users','GG-Sales-Users','GG-All-Staff','GG-IT-Helpdesk','GG-M365-BusinessPremium'
$locals   = 'DL-Share-Finance-RW','DL-Share-HR-RW','DL-Share-Public-R'
foreach ($g in $globals) { if (-not (Get-ADGroup -Filter "Name -eq '$g'")) { New-ADGroup $g -GroupScope Global -GroupCategory Security -Path $groupsOU } }
foreach ($g in $locals)  { if (-not (Get-ADGroup -Filter "Name -eq '$g'")) { New-ADGroup $g -GroupScope DomainLocal -GroupCategory Security -Path $groupsOU } }
Add-ADGroupMember DL-Share-Finance-RW -Members GG-Finance-Users
Add-ADGroupMember DL-Share-HR-RW      -Members GG-HR-Users
Add-ADGroupMember DL-Share-Public-R   -Members GG-All-Staff

# Users
$report = foreach ($u in Import-Csv $CsvPath) {
  $sam = ("$($u.FirstName).$($u.LastName)").ToLower()
  if (Get-ADUser -Filter "SamAccountName -eq '$sam'") { Write-Host "Exists: $sam"; continue }
  $temp = 'Cfx-' + -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 12 | ForEach-Object { [char]$_ }) + '!'
  New-ADUser -Name "$($u.FirstName) $($u.LastName)" -GivenName $u.FirstName -Surname $u.LastName `
    -SamAccountName $sam -UserPrincipalName "$sam@$upnSuffix" -DisplayName "$($u.FirstName) $($u.LastName)" `
    -Department $u.Department -Title $u.Title -Office $u.Office -Company 'CloudFix Tech' `
    -Path "OU=$($u.Department),OU=Users,OU=_CloudFix,$root" `
    -AccountPassword (ConvertTo-SecureString $temp -AsPlainText -Force) -ChangePasswordAtLogon $true -Enabled $true
  Add-ADGroupMember "GG-$($u.Department)-Users" -Members $sam
  Add-ADGroupMember 'GG-All-Staff' -Members $sam
  Write-Host "Created: $sam"
  [pscustomobject]@{ User = $sam; TempPassword = $temp }
}
if ($report) {
  $report | Export-Csv "$env:USERPROFILE\Desktop\temp-passwords.csv" -NoTypeInformation   # never commit this file
}

# Managers and helpdesk
Get-ADUser -Filter "Department -eq 'Finance' -and Title -ne 'Finance Manager'" | Set-ADUser -Manager 'amara.diallo'
Add-ADGroupMember GG-IT-Helpdesk -Members 'lea.schmidt'
Add-ADGroupMember GG-M365-BusinessPremium -Members (Get-ADGroupMember GG-All-Staff)
