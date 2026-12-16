# Episode 2: Group Policy by hand and as code

![Thumbnail](screenshots/ep2/thumbnail.png)

**Video:** [Watch on YouTube](https://youtu.be/fRtsKhVxXOs)

Same PC, two users, two different experiences. Amara (Finance) cannot open Control Panel and gets the Finance drive; Modou (IT) keeps Control Panel and never sees it. In this episode I build the CloudFix Tech Group Policy, partly by hand in Group Policy Management and partly as a PowerShell script.

![Same PC, two users](screenshots/ep2/01-same-pc-two-users.jpg)

## What gets built

| GPO or policy | Linked to | What it does | Built |
| --- | --- | --- | --- |
| ADMX Central Store | SYSVOL | Every admin sees the same, current policy templates | PowerShell |
| `USR-Desktop-Lock` | `_CloudFix > Users` | Password-protected screen saver after 15 minutes | By hand |
| `USR-Restrictions-Staff` | Finance, HR, Sales (not IT) | No Control Panel or Settings, no writing to USB drives | [Script](../scripts/03-New-CloudFixGPOs.ps1) |
| `CMP-Security-Baseline` | `_CloudFix > Computers` | Firewall on for all profiles, SMBv1 off, LLMNR off, logon banner | [Script](../scripts/03-New-CloudFixGPOs.ps1) |
| `FGPP-Admins` | Domain Admins group | Fine-grained password policy: 10-character minimum (lab values) | [Script](../scripts/03-New-CloudFixGPOs.ps1) |
| `USR-Drive-Mappings` | `_CloudFix > Users` | P: for everyone; F: only for `GG-Finance-Users` (item-level targeting) | By hand |

## Run it yourself

1. Use a **test** domain controller, never production. Episode 1's OUs and groups must exist.
2. Create the ADMX Central Store (safe to run again):

```powershell
Copy-Item C:\Windows\PolicyDefinitions\* \\<your-domain>\SYSVOL\<your-domain>\Policies\PolicyDefinitions\ -Recurse -Force
```

3. Run the script in PowerShell **as administrator**:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope Process
Set-Location C:\Lab\scripts
.\03-New-CloudFixGPOs.ps1
```

4. Build `USR-Desktop-Lock` and `USR-Drive-Mappings` in Group Policy Management:
   - Screen lock: User Configuration > Policies > Administrative Templates > Control Panel > Personalization.
   - Drive maps: User Configuration > Preferences > Windows Settings > Drive Maps. On the Finance drive: Common > Item-level targeting > Security Group > `GG-Finance-Users`.
5. On the client: `gpupdate /force`, sign out and back in, then `gpresult /r`.

![The GPOs in Group Policy Management](screenshots/ep2/02-gpos-in-gpmc.jpg)

## Proof

| User | Control Panel | Drives |
| --- | --- | --- |
| Amara (Finance) | Blocked by `USR-Restrictions-Staff` | P: and F: |
| Modou (IT) | Opens | P: only |

![Amara's drives](screenshots/ep2/05-amara-drives.jpg)
![Modou has no F: drive](screenshots/ep2/06-modou-no-f-drive.jpg)

## Problems I hit and how I fixed them

**1. "An item with the specified name ... PolicyDefinitions already exists"**
The Central Store already existed from an earlier test, so `Copy-Item` refused to create the folder again. Nothing was broken. Copying the folder's *contents* with `-Force` is safe to repeat. Check it worked by editing any GPO: Administrative Templates should say *"retrieved from the central store"*.

**2. "Cannot validate argument on parameter 'Name'. Value cannot be null"**
I ran one `Set-GPRegistryValue` line on its own. Its `-Name $g.DisplayName` depends on `$g` from the `New-GPO` line above it, so in a fresh window `$g` was empty. A second trap: if `New-GPO` fails because the GPO already exists, `$g` also stays empty. The script now uses `Get-OrNewGPO`, which reuses an existing GPO, so it is safe to run more than once.

## Still to come

- Default Domain Policy password settings and `Backup-GPO` with HTML reports are part of the lab but not yet shown on video.
- In the recording, F: points at the Public share; in a full build it points at a separate Finance share readable only by `GG-Finance-Users`.
