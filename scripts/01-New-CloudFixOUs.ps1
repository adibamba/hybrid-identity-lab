<#
.SYNOPSIS
    Creates the CloudFix Tech OU structure in Active Directory.

.DESCRIPTION
    Builds every OU under _CloudFix (users by department, computers, servers,
    groups, service accounts, admin and disabled). The script is idempotent:
    OUs that already exist are reported and skipped, so it is safe to run again.
    New OUs are protected from accidental deletion. Finally, redircmp makes
    newly joined computers land in the Workstations OU.

.NOTES
    Lab only. Run on a domain controller in PowerShell as administrator.
    Part of the CloudFix Hybrid Identity Lab, Episode 1.
#>

$root = (Get-ADDomain).DistinguishedName
$tree = @(
  '_CloudFix',
  'Users,_CloudFix','Finance,Users,_CloudFix','HR,Users,_CloudFix','IT,Users,_CloudFix','Sales,Users,_CloudFix',
  'Computers,_CloudFix','Workstations,Computers,_CloudFix','Laptops,Computers,_CloudFix',
  'Servers,_CloudFix','Groups,_CloudFix','Security,Groups,_CloudFix','Distribution,Groups,_CloudFix',
  'Service Accounts,_CloudFix','Admin,_CloudFix','Admin Accounts,Admin,_CloudFix','Admin Groups,Admin,_CloudFix',
  'Disabled,_CloudFix'
)

foreach ($path in $tree) {
  $parts  = $path -split ','
  $name   = $parts[0]
  # @() keeps this an array, so a single parent OU is joined with a comma
  # instead of glued onto the domain name (the bug shown in Episode 1)
  $parent = (@($parts | Select-Object -Skip 1 | ForEach-Object { "OU=$_" }) + $root) -join ','
  $dn     = "OU=$name,$parent"
  try {
    Get-ADOrganizationalUnit -Identity $dn -ErrorAction Stop | Out-Null
    Write-Host "Exists:  $dn"
  } catch {
    New-ADOrganizationalUnit -Name $name -Path $parent -ProtectedFromAccidentalDeletion $true
    Write-Host "Created: $dn"
  }
}

# New computers that join the domain land in Workstations instead of the default Computers container
redircmp "OU=Workstations,OU=Computers,OU=_CloudFix,$root"
