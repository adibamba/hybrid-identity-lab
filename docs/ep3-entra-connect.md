# Episode 3: Connecting on-prem Active Directory to Microsoft 365

![Thumbnail](screenshots/ep3/thumbnail.png)

**Video:** [Watch on YouTube](https://youtu.be/mX-y1OzuhWI)

My Active Directory users lived only on my server. In this episode I install Microsoft Entra Connect Sync on the domain controller, sync only the CloudFix OUs with password hash sync, run a sync on demand with PowerShell, and prove in Entra ID and the Microsoft 365 admin center that the same users now exist in the cloud with the same password.

## What gets configured

| Setting | Choice | Why |
| --- | --- | --- |
| Where it runs | The existing domain controller (`cloud.lab`) | Lab only. In production Entra Connect gets its own server |
| Sign-in method | Password hash synchronization | Users keep one password; only a hash of it leaves the server |
| AD connector account | Created by the wizard | The sync service does not use my admin account |
| UPN suffix | `lab.cloudfix.tech` (verified in the tenant) | `cloud.lab` can never be verified, so users sign in with the lab suffix |
| Filtering | Only the `_CloudFix` OUs | Built-in admin and service accounts stay on-prem |
| First sync | Started when configuration completes | |

![lab.cloudfix.tech is verified](screenshots/ep3/02-upn-suffix-verified.jpg)

## Before you start

1. Add `lab.cloudfix.tech` as a custom domain in the Entra admin center. A subdomain of an already verified domain is verified straight away.
2. Add the UPN suffix in AD and move the users to it:

```powershell
Get-ADForest | Set-ADForest -UPNSuffixes @{Add='lab.cloudfix.tech'}
Get-ADUser -Filter * -SearchBase "OU=Users,OU=_CloudFix,$((Get-ADDomain).DistinguishedName)" |
  ForEach-Object { Set-ADUser $_ -UserPrincipalName ($_.UserPrincipalName -replace '@.*$','@lab.cloudfix.tech') }
```

3. Create a cloud-only break-glass Global Administrator before connecting anything.

## Run a sync on demand

Entra Connect syncs every 30 minutes by itself. To sync now, on the server running Entra Connect, in PowerShell as administrator:

```powershell
Import-Module ADSync
Start-ADSyncSyncCycle -PolicyType Delta      # changes since the last sync
Start-ADSyncSyncCycle -PolicyType Initial    # full sync, after changing filtering or rules
Get-ADSyncScheduler                          # schedule and next run
```

![Result: Success](screenshots/ep3/04-start-adsyncsynccycle.jpg)

## Proof

![On-premises sync: Yes](screenshots/ep3/05-on-premises-sync-yes.jpg)

In Entra ID every lab user shows **On-premises sync enabled: Yes**. In the Microsoft 365 admin center (Active users > choose columns > Sync status), a building icon means synced from Active Directory and a cloud icon means a cloud-only account.

![Synced and cloud-only accounts](screenshots/ep3/06-synced-vs-cloud-icons.jpg)

## Problems I hit and how I fixed them

**1. "The term 'start-ADSyncCycle' is not recognized"**
A typo. The cmdlet name has Sync twice: `Start-ADSyncSyncCycle`. The first Sync is the module name (ADSync), the second is the action (SyncCycle). Pressing Tab after `Start-ADSync` completes it.

**2. "Import-Module ADSync" not found**
Load the module by its full path:

```powershell
Import-Module "C:\Program Files\Microsoft Azure AD Sync\Bin\ADSync\ADSync.psd1"
```

## Security notes

- Passwords had been written in AD **Description** fields for two lab accounts. Any user who can read the directory can see those, so they are blurred in the video and should be cleared.
- Admin sign-in email addresses and the tenant's `onmicrosoft.com` name are blurred in the video.
