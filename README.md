# Hybrid Identity Lab: Active Directory to Microsoft 365 and Intune

**In 30 seconds:** a small company runs on-premises Active Directory and wants Microsoft 365 and modern device management without rebuilding its identity. I built that end to end in a home lab: Active Directory automated with PowerShell, Group Policy as code, a hybrid connection to Microsoft Entra ID with Entra Connect, and domain-joined PCs that enrol into Intune with no IT visit. Every step is filmed, scripted and documented.

**Result:** one identity and one password for every user, on-prem and in the cloud, and a Windows 11 PC (`CFX-WS-001`) that went from "domain joined only" to hybrid joined and Intune-managed through Group Policy alone.

[Watch the series (4 episodes)](https://www.youtube.com/playlist?list=PLEMCOVrGtgT4) · [Architecture](#2-architecture) · [Key decisions](docs/decisions.md) · [Deploy it](#6-how-to-deploy)

![Architecture](docs/architecture.png)

*Built by Abdoulie A. Jallow for CloudFix. This is a lab with a fictional company and fictional users, not client work.*

---

## 1. The business problem

**Scenario:** CloudFix Tech, a fictional 12-person company (Finance, HR, IT, Sales), has a Windows Server domain. It wants to move to Microsoft 365 Business Premium.

| Pain today | What it costs | What the lab delivers |
| --- | --- | --- |
| Users and groups created by hand | Slow onboarding, inconsistent permissions | Users, OUs and groups created from a CSV by script, safe to rerun |
| Settings configured PC by PC | Drift, no security baseline | Group Policy for restrictions, a computer security baseline and drive maps, partly as code |
| Separate cloud accounts | Two passwords, duplicate admin work | Entra Connect with password hash sync: one identity, one password |
| New PCs set up manually | IT time per device, no central view | Hybrid Microsoft Entra join and Intune auto-enrolment through one GPO |

## 2. Architecture

| Component | Role in the lab |
| --- | --- |
| Domain controller, Windows Server 2025 (`cloud.lab`) | AD DS, DNS, AD Certificate Services, Entra Connect Sync |
| Windows 11 client `CFX-WS-001` | Domain-joined workstation, later hybrid joined and Intune-managed |
| Microsoft Entra ID and Microsoft 365 | Cloud identity, group-based licensing (Business Premium) |
| Microsoft Intune | Device management, dynamic device group, compliance policy |
| Firewall and a separate attack LAN (Kali) | Network separation for security testing |

**Identity flow:** AD users in the `_CloudFix` OUs → Entra Connect (password hash sync, OU filtering, verified sign-in suffix `lab.cloudfix.tech`) → Entra ID → licence through the group `GG-M365-BusinessPremium`.

**Device flow:** a PC in the `Workstations` OU reads the service connection point → registers and gets a certificate → Entra Connect syncs the computer object → hybrid joined → the GPO `HYB-Intune-AutoEnroll` enrols it into Intune → it joins the dynamic group `Hybrid-Joined-Devices`.

Machines, IP plan, OU tree and the AGDLP group model: [docs/lab-design.md](docs/lab-design.md).

## 3. Key decisions

Each decision with the alternatives and the reasoning is in **[docs/decisions.md](docs/decisions.md)**. In short:

| Decision | Chosen | Instead of | Why |
| --- | --- | --- | --- |
| Identity model | Hybrid: keep AD, sync to Entra ID | Cloud-only rebuild | The company already depends on AD; sync avoids a migration |
| Sign-in method | Password hash sync | Pass-through auth, federation | Simplest, and cloud sign-in keeps working if on-prem is down |
| Sync scope | Only the `_CloudFix` OUs | Whole domain | Built-in admin and service accounts never reach the cloud |
| Sign-in suffix | Verified `lab.cloudfix.tech` | `cloud.lab` | A `.lab` domain can never be verified; the suffix keeps lab users apart from real accounts |
| Device join | Hybrid Microsoft Entra join | Entra join, rebuild PCs | Existing domain PCs keep Group Policy and file shares |
| Enrolment | GPO auto-enrolment, user credential | Manual enrolment, Autopilot | Zero touch for PCs that already exist |
| Permissions | AGDLP groups | Rights on user accounts | Access follows roles; joiners and leavers are one group change |
| Automation | Scripts that are safe to run again | One-off clicks | Repeatable builds and fewer mistakes |

## 4. Proof it works

| Before | After |
| --- | --- |
| ![dsregcmd before: AzureAdJoined NO](docs/screenshots/ep4/01-dsregcmd-before.jpg) | ![dsregcmd after: AzureAdJoined YES](docs/screenshots/ep4/08-dsregcmd-azureadjoined-yes.jpg) |
| Lab users exist only on-prem | ![On-premises sync enabled: Yes](docs/screenshots/ep3/05-on-premises-sync-yes.jpg) |

- **Intune:** `CFX-WS-001` managed by Intune, ownership Corporate ([screenshot](docs/screenshots/ep4/09-intune-windows-devices.jpg))
- **Dynamic group:** the PC joins `Hybrid-Joined-Devices` by itself ([screenshot](docs/screenshots/ep4/10-dynamic-group-member.jpg))
- **Group Policy:** same PC, two users: Finance is restricted and gets the F: drive, IT is not ([screenshot](docs/screenshots/ep2/01-same-pc-two-users.jpg))
- **Users from CSV:** the result in Active Directory Users and Computers ([screenshot](docs/screenshots/ep1/04-result-aduc.jpg))

## 5. What went wrong and how I fixed it

**Intune enrolment failed silently (Event 76).** The GPO applied, but nothing enrolled. The device log showed Event 76, "not joined". I traced the enrolment chain step by step: licence, MDM user scope, GPO and the join. The service connection point did not exist, so the PC could never hybrid join. I configured it in Entra Connect device options, confirmed the computer certificate, ran a delta sync, and the PC enrolled. Full walk-through: [Episode 4 notes](docs/ep4-intune-enrolment.md#4-trigger-it-and-why-nothing-happened).

Other problems I hit and fixed:

- **Broken OU paths from PowerShell:** a single result is not an array, which produced `OU=_CloudFixDC=cloud,DC=lab`. Wrapping it in `@( )` fixed it ([Episode 1](docs/ep1-ad-powershell.md#problems-i-hit-and-how-i-fixed-them)).
- **A GPO script failed when rerun:** an empty `$g` after `New-GPO` failed on an existing GPO. The script now reuses existing GPOs ([Episode 2](docs/ep2-group-policy.md#problems-i-hit-and-how-i-fixed-them)).
- **Trust relationship broken after renaming a PC:** renamed without domain credentials; fixed with `Rename-Computer -DomainCredential` ([Episode 1](docs/ep1-ad-powershell.md#problems-i-hit-and-how-i-fixed-them)).
- **Sync module not found:** loaded ADSync by its full path ([Episode 3](docs/ep3-entra-connect.md#problems-i-hit-and-how-i-fixed-them)).

Troubleshooting cheat sheet for hybrid join and enrolment: [Episode 4](docs/ep4-intune-enrolment.md#troubleshooting-cheat-sheet).

## 6. How to deploy

**Prerequisites:** a Windows Server domain controller in a **test** lab (never production), a Windows 11 client, and a Microsoft 365 tenant with licences that include Intune (for Episodes 3 and 4).

| Step | Run or configure | Verify |
| --- | --- | --- |
| 1. OUs | `scripts/01-New-CloudFixOUs.ps1` | OU tree in ADUC |
| 2. Users and groups | `scripts/02-New-CloudFixUsers.ps1` (reads `data/users.csv`) | 12 users, AGDLP groups |
| 3. Group Policy | `scripts/03-New-CloudFixGPOs.ps1`, plus the by-hand GPOs in [Episode 2](docs/ep2-group-policy.md) | `gpresult /r` on the client |
| 4. Hybrid identity | Entra Connect wizard: password hash sync, OU filtering, UPN suffix ([Episode 3](docs/ep3-entra-connect.md)) | On-premises sync enabled: Yes |
| 5. Hybrid join | Entra Connect > Configure device options > SCP ([Episode 4](docs/ep4-intune-enrolment.md)) | `dsregcmd /status`: AzureAdJoined YES |
| 6. Intune enrolment | Licence group, MDM user scope, `scripts/04-New-IntuneAutoEnrollGPO.ps1` | Device in Intune > Devices > Windows |

Run the scripts on the domain controller, in PowerShell **as administrator**, in number order.

## 7. Security, and what production would need

Done in the lab:

- Admin accounts sit in an OU that is never synced, and the Episode 3 prerequisites create a cloud-only break-glass Global Administrator before anything is connected.
- The sync service uses its own connector account, not an admin account.
- A computer baseline: firewall on, SMBv1 and LLMNR off; a fine-grained password policy for admins.
- Tenant IDs, device IDs and admin email addresses are blurred or left out of the videos and screenshots.

Production would add:

- At least two domain controllers, with Entra Connect and the certification authority on their own Tier 0 servers.
- MFA and Conditional Access, tiered admin accounts and Windows LAPS.
- An assigned compliance policy (BitLocker, firewall, antivirus); `HYB-Compliance-Win11` exists but is not assigned yet.
- Backup and monitoring for the domain controllers and the sync server.

## 8. Video series and notes

| Episode | Topic | Video | Files |
| --- | --- | --- | --- |
| 1 | Building a company in Active Directory with PowerShell | [YouTube](https://youtu.be/VkaX9p2e6pM) | [scripts](scripts/) · [notes](docs/ep1-ad-powershell.md) |
| 2 | Group Policy by hand and as code | [YouTube](https://youtu.be/fRtsKhVxXOs) | [script](scripts/03-New-CloudFixGPOs.ps1) · [notes](docs/ep2-group-policy.md) |
| 3 | Connecting on-prem Active Directory to Microsoft 365 | [YouTube](https://youtu.be/mX-y1OzuhWI) | [notes](docs/ep3-entra-connect.md) |
| 4 | Hybrid join and Intune enrolment through Group Policy | [YouTube](https://youtu.be/vUukGr9xGBE) | [script](scripts/04-New-IntuneAutoEnrollGPO.ps1) · [notes](docs/ep4-intune-enrolment.md) |
| 5 | Joiner, mover, leaver automation | _planned_ | |

## Skills shown

Active Directory · PowerShell · Group Policy · Microsoft Entra ID · Entra Connect Sync · Hybrid Microsoft Entra join · Microsoft Intune · Microsoft 365 licensing · AGDLP · Windows Server 2025 · Troubleshooting with event logs and `dsregcmd`

## Repository layout

```text
docs/        decisions, lab design, episode notes, architecture diagram, screenshots
scripts/     PowerShell scripts, numbered in the order you run them
data/        input files (fictional users)
```

## License

[MIT](LICENSE)
