# Episode 4: Enrolling a domain-joined PC into Intune with Group Policy

![Thumbnail](screenshots/ep4/thumbnail.png)

**Video:** [Watch on YouTube](https://youtu.be/vUukGr9xGBE)

My Windows 11 client `CFX-WS-001` was joined to the `cloud.lab` domain, but Microsoft Entra ID and Intune had never heard of it. In this episode I enrol it into Intune automatically, without touching the device: a licence, the MDM user scope, a Group Policy, and a hybrid join. My first attempt failed with Event 76, and the fix was the hybrid join I had not configured yet.

## The enrolment chain

Five things have to line up. Miss one and nothing happens, often without an obvious error.

| # | Link | Where | What I set |
| --- | --- | --- | --- |
| 1 | Licence that includes Intune | Microsoft 365 admin center | Business Premium (Intune Plan 1) assigned to the group `GG-M365-BusinessPremium` |
| 2 | User is in the MDM user scope | Intune > Devices > Enrollment > Automatic Enrollment | MDM user scope: **Some** > `GG-All-Staff` |
| 3 | Group Policy tells the PC to enrol | GPMC, `Workstations` OU | `HYB-Intune-AutoEnroll`: auto MDM enrolment, **User Credential** |
| 4 | Hybrid Microsoft Entra join | Entra Connect on the DC | Device options > Hybrid Microsoft Entra join, SCP for `cloud.lab` |
| 5 | The device enrols itself | The client | Scheduled task under `EnterpriseMgmt`, Event 75 |

## 0. Starting point

On the client, `dsregcmd /status` showed `DomainJoined : YES` and `AzureAdJoined : NO`.

![dsregcmd before](screenshots/ep4/01-dsregcmd-before.jpg)

## 1. The licence

I assign Microsoft 365 Business Premium to a group, not to users one by one. Every member inherits it, which shows on the user as "inherited from a group".

![Licence inherited from the group](screenshots/ep4/02-licence-inherited.jpg)

## 2. Who can enrol: MDM user scope

Intune admin center > **Devices > Enrollment > Windows > Automatic Enrollment**. The scope was **None**, so nobody could enrol automatically. I set it to **Some** and picked `GG-All-Staff`.

![MDM user scope](screenshots/ep4/03-mdm-user-scope.jpg)

## 3. The Group Policy

GPMC > `_CloudFix > Computers > Workstations` > **Create a GPO in this domain, and Link it here** > `HYB-Intune-AutoEnroll`, then edit:

`Computer Configuration > Policies > Administrative Templates > Windows Components > MDM`
> **Enable automatic MDM enrollment using default Microsoft Entra credentials** = **Enabled**, credential type **User Credential**

![User Credential](screenshots/ep4/04-gpo-user-credential.jpg)
![Setting enabled](screenshots/ep4/05-gpo-enabled.jpg)

Or as code, on the DC: [`scripts/04-New-IntuneAutoEnrollGPO.ps1`](../scripts/04-New-IntuneAutoEnrollGPO.ps1). No MDM folder in the editor? Copy newer ADMX files from the Windows 11 client into the Central Store:

```powershell
Copy-Item C:\Windows\PolicyDefinitions\* \\cloud.lab\SYSVOL\cloud.lab\Policies\PolicyDefinitions\ -Recurse -Force
```

## 4. Trigger it, and why nothing happened

```powershell
gpupdate /force
gpresult /r /scope computer   # HYB-Intune-AutoEnroll is listed under Applied Group Policy Objects
```

I signed in as `CLOUD\amara.diallo` and waited. Nothing. The `EnterpriseMgmt` folder in Task Scheduler stayed empty, and the log
`Applications and Services Logs > Microsoft > Windows > DeviceManagement-Enterprise-Diagnostics-Provider` was full of **Event 76**:
*Auto MDM Enroll: Device Credential (0x0), Failed (The system tried to delete the JOIN of a drive that is not joined.)*

![Event 76](screenshots/ep4/06-event-76-not-joined.jpg)

The GPO was fine. The device was not hybrid joined, so there was nothing to enrol with.

## 5. The fix: hybrid Microsoft Entra join

How it works:

1. The PC reads the **service connection point (SCP)** from AD, which says which tenant to join.
2. The PC registers itself and writes a certificate to its computer object (`userCertificate`).
3. **Entra Connect** syncs the computer object to Entra ID.
4. The user signs in and gets a **Primary Refresh Token (PRT)**.
5. Only then does the GPO's scheduled task enrol the device into Intune.

On the DC, check whether the SCP exists:

```powershell
Get-ADObject -SearchBase "CN=Configuration,$((Get-ADRootDSE).rootDomainNamingContext)" `
  -Filter "Name -eq '62a0ff2e-97b9-4513-943f-0d221bd30080'" -Properties keywords | Select-Object -Expand keywords
```

Nothing came back, so in **Microsoft Entra Connect Sync > Configure > Configure device options**:
Hybrid Microsoft Entra join > Windows 10 or later domain-joined devices > SCP for `cloud.lab` (Authentication service: Microsoft Entra ID, Enterprise Admin credentials) > Configure.

![Entra Connect device options](screenshots/ep4/07-entra-connect-device-options.jpg)

Make sure the `Workstations` OU is in the sync scope (Customize synchronization options > Domain and OU filtering). Then:

```powershell
# On the client: run Task Scheduler > Microsoft > Windows > Workplace Join > Automatic-Device-Join, or restart
# On the DC: the computer now has a certificate
Get-ADComputer CFX-WS-001 -Properties userCertificate | Select-Object Name, @{n='Certs';e={$_.userCertificate.Count}}
Import-Module ADSync
Start-ADSyncSyncCycle -PolicyType Delta
```

After a fresh sign-in on the client: `AzureAdJoined : YES`.

![AzureAdJoined YES](screenshots/ep4/08-dsregcmd-azureadjoined-yes.jpg)

## 6. The proof

Intune > **Devices > Windows**: `CFX-WS-001`, managed by **Intune**, ownership **Corporate**.

![Intune Windows devices](screenshots/ep4/09-intune-windows-devices.jpg)

## 7. Target and comply

A dynamic device group `Hybrid-Joined-Devices` with one rule:

```text
(device.deviceTrustType -eq "ServerAd")
```

| deviceTrustType | Means |
| --- | --- |
| `ServerAd` | Hybrid joined (AD + Entra ID) |
| `AzureAd` | Microsoft Entra joined |
| `Workplace` | Microsoft Entra registered |

A few minutes later the PC is a member on its own.

![Dynamic group member](screenshots/ep4/10-dynamic-group-member.jpg)

I also created the Windows compliance policy `HYB-Compliance-Win11`. It has default settings and no assignment yet. "Compliant" in the device list only means no policy has failed. **Next:** require BitLocker, the firewall and antivirus, and assign it to `Hybrid-Joined-Devices`.

## Troubleshooting cheat sheet

| Symptom | Check | Likely cause |
| --- | --- | --- |
| GPO not in `gpresult` | `Get-ADComputer CFX-WS-001` (which OU?) | PC outside the Workstations OU, link disabled |
| No MDM folder in the GPO editor | Central Store ADMX version | Old templates; copy from Windows 11 |
| `EnterpriseMgmt` empty, Event 76 "not joined" | `dsregcmd /status` | Not hybrid joined |
| `AzureAdJoined : NO` | SCP query, `userCertificate` count, User Device Registration log (Event 304/305) | No SCP, OU not synced, no sync yet |
| `AzureAdPrt : NO` | Sign out and in (not unlock) | User not synced, wrong UPN suffix |
| Event 76 with an access or licence error | User licence and MDM user scope | User not allowed to enrol |

Network: the client needs outbound 443 to `enterpriseregistration.windows.net`, `login.microsoftonline.com` and `device.login.microsoftonline.com` (`Test-NetConnection <host> -Port 443`).

## Security notes

- Device IDs, thumbprints, tenant IDs and object IDs are blurred or left out of the video and screenshots.
- A GPO called `Disable Windows Defender` from the attack-lab work also applies to this OU. Once the compliance policy requires antivirus, it will mark the PC noncompliant, so unlink it or keep it as a deliberate finding.
- Entra Connect runs on the domain controller in this lab only. In production it gets its own server, and the TPM-backed device certificate is recommended.
