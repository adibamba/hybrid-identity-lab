# Key decisions

Short decision records for the Hybrid Identity Lab: the context, what I chose, what I rejected, and the consequences. The scenario is a fictional small company (CloudFix Tech) with existing on-premises Active Directory moving to Microsoft 365.

---

## 1. Hybrid identity instead of a cloud-only rebuild

**Context.** The company's users, groups, file shares and PCs all depend on Active Directory. It wants Microsoft 365 and Intune.

**Decision.** Keep Active Directory as the source of identity and sync it to Microsoft Entra ID with Entra Connect Sync.

**Rejected.** Recreating everyone as cloud-only accounts and rebuilding the PCs as Entra-joined devices.

**Consequences.** No migration day and no second set of accounts. Users and group changes are still made on-prem. The sync server becomes a critical (Tier 0) system that needs protecting.

## 2. Password hash sync as the sign-in method

**Context.** Users must sign in to Microsoft 365 with the same password they use on their PC.

**Decision.** Password hash synchronization.

**Rejected.** Pass-through authentication (needs on-prem agents to be up for every cloud sign-in) and federation with AD FS (extra servers and certificates for a 12-person company).

**Consequences.** Simplest to run, and cloud sign-in keeps working if the on-prem servers are down. Only a hash of the password hash leaves the server. A password change on-prem reaches the cloud within minutes.

## 3. Sync only the company OUs

**Context.** A domain contains built-in admin accounts, service accounts and objects the cloud does not need.

**Decision.** OU filtering: only the `_CloudFix` OUs are synced. The `Admin` OU is never synced.

**Rejected.** Syncing the whole domain.

**Consequences.** Privileged on-prem accounts cannot be attacked through the cloud. New OUs, such as `Workstations` for hybrid join, must be added to the sync scope deliberately.

## 4. A verified sign-in suffix instead of `cloud.lab`

**Context.** Users must sign in to the cloud with a domain the tenant has verified. `cloud.lab` is not a public domain and can never be verified.

**Decision.** Add the UPN suffix `lab.cloudfix.tech` (a subdomain of a verified domain) in AD and move the lab users to it before the first sync.

**Rejected.** Syncing with the `onmicrosoft.com` fallback names.

**Consequences.** Users sign in with a proper company address, and lab users can never collide with real accounts.

## 5. Hybrid Microsoft Entra join for existing PCs

**Context.** The company's PCs are already domain joined and use Group Policy and file shares.

**Decision.** Hybrid Microsoft Entra join, configured through Entra Connect device options (service connection point for `cloud.lab`).

**Rejected.** Wiping the PCs and Entra-joining them, or Autopilot.

**Consequences.** PCs keep Group Policy and on-prem access and gain a cloud identity. Hybrid join depends on the SCP, a synced computer object and a fresh user sign-in; without them, Intune enrolment fails with Event 76 (see [Episode 4](ep4-intune-enrolment.md)). New PCs bought later would suit Autopilot better.

## 6. Intune enrolment through Group Policy, with the user credential

**Context.** Existing PCs should enrol into Intune without anyone touching them.

**Decision.** The GPO `HYB-Intune-AutoEnroll` on the `Workstations` OU: automatic MDM enrolment with default Microsoft Entra credentials, **User Credential**. Licensing through the group `GG-M365-BusinessPremium` and the MDM user scope set to `GG-All-Staff`.

**Rejected.** Manual enrolment from Settings on each PC; Device Credential (meant for co-management with Configuration Manager, which the lab does not have).

**Consequences.** Zero touch for every PC in the OU. The device is linked to the signed-in, licensed user. The scheduled task only runs after hybrid join succeeds.

## 7. AGDLP group model

**Context.** Permissions on shares and delegation must survive staff changes.

**Decision.** Accounts go into Global groups by role, Global groups into Domain Local groups per resource, and only Domain Local groups get Permissions.

**Rejected.** Giving rights to individual user accounts.

**Consequences.** A joiner, mover or leaver is a group membership change, not a permission change on every share. The same groups also drive cloud licensing.

## 8. Scripts that are safe to run again

**Context.** A lab gets rebuilt often, and a half-finished run must not leave a mess.

**Decision.** PowerShell scripts that check before they create: existing OUs, users and GPOs are reused, not duplicated. Inputs come from a CSV.

**Rejected.** One-off clicks in the consoles for the repeatable parts.

**Consequences.** The build is repeatable and reviewable in Git. Some steps (the Entra Connect wizard, parts of Group Policy) are still done by hand and documented with screenshots.

## 9. All roles on one domain controller (lab only)

**Context.** One desktop PC hosts the whole lab.

**Decision.** AD DS, DNS, AD Certificate Services and Entra Connect all run on one domain controller.

**Rejected for the lab.** Two domain controllers and separate servers for sync and the certification authority, as in the reference design.

**Consequences.** Saves resources, but it is a single point of failure and mixes tiers. In production: at least two DCs, and Entra Connect and the CA on their own Tier 0 servers.
