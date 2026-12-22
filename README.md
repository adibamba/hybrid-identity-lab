# Hybrid Identity Lab

A home lab where I build a small company's IT the way real organisations run it: Active Directory automated with PowerShell, Group Policy as code, a hybrid connection to Microsoft 365 with Microsoft Entra Connect, and zero-touch Intune enrolment. Built and documented by **Abdoulie A. Jallow** for **CloudFix**, with a video for every step.

![Architecture](docs/architecture.png)

## Video series

| Episode | Topic | Video | Files |
| --- | --- | --- | --- |
| 1 | Building a company in Active Directory with PowerShell | [YouTube](https://youtu.be/VkaX9p2e6pM) | [scripts](scripts/) · [notes](docs/ep1-ad-powershell.md) |
| 2 | Group Policy by hand and as code | [YouTube](https://youtu.be/fRtsKhVxXOs) | [script](scripts/03-New-CloudFixGPOs.ps1) · [notes](docs/ep2-group-policy.md) |
| 3 | Connecting on-prem Active Directory to Microsoft 365 | [YouTube](https://youtu.be/mX-y1OzuhWI) | [notes](docs/ep3-entra-connect.md) |
| 4 | Hybrid join and Intune enrolment through Group Policy | [YouTube](https://youtu.be/vUukGr9xGBE) | [script](scripts/04-New-IntuneAutoEnrollGPO.ps1) · [notes](docs/ep4-intune-enrolment.md) |
| 5 | Joiner, mover, leaver automation | _planned_ | |

## Lab at a glance

- **VirtualBox** on one desktop PC: Windows Server 2025 domain controller (`cloud.lab`), Windows 11 client, firewall, and a separate Kali attack LAN for security testing
- **Network** 10.0.1.0/24 for the company, 10.0.3.0/24 for the attack LAN
- **Fictional company** CloudFix Tech: 12 users in Finance, HR, IT and Sales
- Full details: [docs/lab-design.md](docs/lab-design.md)

## What this lab demonstrates

- OU design and the AGDLP group model, created idempotently from a CSV with PowerShell (Episode 1)
- Group Policy built by hand and as code: Central Store, OU-targeted restrictions, a computer security baseline, a fine-grained admin password policy and drive maps with item-level targeting (Episode 2)
- Hybrid identity with Microsoft Entra Connect Sync: password hash sync, OU filtering, a verified UPN suffix and on-demand sync from PowerShell (Episode 3)
- Zero-touch Intune enrolment of domain-joined PCs: group-based licensing, MDM user scope, an auto-enrolment GPO, hybrid Microsoft Entra join, Event 76 troubleshooting and a dynamic device group (Episode 4)
- _More with each episode: compliance policies, Windows LAPS_

## Repository layout

```text
docs/        lab design, episode notes, architecture diagram, screenshots
scripts/     PowerShell scripts, numbered in the order you run them
data/        input files (fictional users)
```

## Run it yourself

1. A Windows Server domain controller in a **test** lab (never production)
2. Copy `scripts/` and `data/` to `C:\Lab` on the DC
3. Run the scripts in number order in PowerShell **as administrator**

Step-by-step instructions are in each episode's notes, starting with [Episode 1](docs/ep1-ad-powershell.md).

## Lessons learned

- A single value in PowerShell is not an array: `@( )` around a pipeline result prevented a broken distinguished name (`OU=_CloudFixDC=cloud,DC=lab`).
- Admin rights on a domain controller only apply in an elevated PowerShell window.
- Rename domain-joined computers with domain credentials, or the trust relationship breaks.
- Intune auto-enrolment through Group Policy fails silently (Event 76, "not joined") until the device is hybrid joined: the SCP, a synced computer object and a fresh user sign-in come first.

## Limits

One domain controller (with Entra Connect and AD Certificate Services on it), a lab tenant sign-in suffix, fictional users. In production, Entra Connect and the certification authority would run on their own servers.

## License

[MIT](LICENSE)
