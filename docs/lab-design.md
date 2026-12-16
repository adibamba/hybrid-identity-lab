# Lab design

![Architecture](architecture.png)

## Overview

A small fictional company, **CloudFix Tech**, built in VirtualBox on a single desktop PC. Active Directory is the source of identity; later episodes connect it to Microsoft Entra ID and Microsoft 365.

## Machines

| Machine | Role | IP |
| --- | --- | --- |
| Firewall / router | Gateway between the ECorp network, the attack LAN and the internet | 10.0.1.1, 10.0.3.1 |
| Domain controller (Windows Server 2025) | AD DS, DNS, AD Certificate Services, Entra Connect Sync | 10.0.1.3 |
| Windows 11 client | Domain-joined workstation for user and Group Policy tests | 10.0.1.2 |
| Kali Linux | Security testing from a separate attack LAN | 10.0.3.2 |

- **Domain:** `cloud.lab` (NetBIOS `CLOUD`), forest and domain functional level Windows Server 2025
- **ECorp network:** 10.0.1.0/24, DNS for all domain machines points to the DC
- **Attack LAN:** 10.0.3.0/24, separated from ECorp by firewall rules
- **Cloud sign-in suffix:** `lab.cloudfix.tech`, so lab users never collide with real accounts

## OU structure

```text
cloud.lab
└─ _CloudFix
   ├─ Users
   │   ├─ Finance
   │   ├─ HR
   │   ├─ IT
   │   └─ Sales
   ├─ Computers
   │   ├─ Workstations
   │   └─ Laptops
   ├─ Servers
   ├─ Groups
   │   ├─ Security
   │   └─ Distribution
   ├─ Service Accounts
   ├─ Admin            (never synced to the cloud)
   │   ├─ Admin Accounts
   │   └─ Admin Groups
   └─ Disabled
```

## Group model (AGDLP)

**A**ccounts go into **G**lobal groups by role, global groups go into **D**omain **L**ocal groups that represent a resource, and only domain local groups receive **P**ermissions.

| Global group (who) | Member of (what) | Permission |
| --- | --- | --- |
| GG-Finance-Users | DL-Share-Finance-RW | Modify on the Finance share |
| GG-HR-Users | DL-Share-HR-RW | Modify on the HR share |
| GG-All-Staff | DL-Share-Public-R | Read on the Public share |
| GG-IT-Helpdesk | (delegation) | Reset passwords in the Users OU |
| GG-M365-BusinessPremium | (synced) | Group-based licensing in Entra ID |

## Design choices and limits

- **One domain controller.** Episode 1's diagram shows a reference design with two DCs and a separate sync server. In this lab those roles run on one DC to save resources; in production Entra Connect would run on a dedicated Tier 0 server.
- **AD Certificate Services on the DC.** Fine for a lab; in production the CA would have its own server. It is also why the DC keeps its generated name: renaming a CA server breaks the CA.
- **Fictional people only.** All users in `data/users.csv` are invented.
- **Lab only.** Never run these scripts against a production domain without review.
