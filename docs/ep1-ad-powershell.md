# Episode 1: Building a company in Active Directory with PowerShell

![Thumbnail](screenshots/ep1/thumbnail.png)

**Video:** [Watch on YouTube](https://youtu.be/VkaX9p2e6pM)

Creating users by clicking through Active Directory Users and Computers is slow and full of mistakes. In this episode I build the whole CloudFix Tech structure (OUs, security groups and users) from a CSV file with two PowerShell scripts, then add a new hire with one line.

## What gets built

- 18 organizational units under `_CloudFix`, protected from accidental deletion
- 7 global and 3 domain local security groups following the AGDLP model
- 12 users in four departments, each with department, title, office, a random temporary password and group memberships
- New computers redirected into the Workstations OU with `redircmp`

## Scripts

| Script | What it does |
| --- | --- |
| [`01-New-CloudFixOUs.ps1`](../scripts/01-New-CloudFixOUs.ps1) | Creates the OU tree; skips OUs that already exist |
| [`02-New-CloudFixUsers.ps1`](../scripts/02-New-CloudFixUsers.ps1) | Creates groups and nests them (AGDLP), then creates one user per row in [`users.csv`](../data/users.csv); skips existing users |

## Run it yourself

1. Use a **test** domain controller, never production.
2. Copy `scripts/` and `data/` to `C:\Lab` on the DC.
3. Open **PowerShell as administrator** (the window title must start with *Administrator:*).
4. Run:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope Process
Set-Location C:\Lab\scripts
.\01-New-CloudFixOUs.ps1
.\02-New-CloudFixUsers.ps1
```

5. Refresh Active Directory Users and Computers (F5). Temporary passwords are in `temp-passwords.csv` on your Desktop.

## Adding a new hire

Add one row to `data/users.csv` and run `02-New-CloudFixUsers.ps1` again. Existing users are reported as `Exists`, and only the new person is created.

```csv
Kemo,Bah,IT,Cloud Engineer,Remote
```

## Screenshots

| | |
| --- | --- |
| ![OU script](screenshots/ep1/01-ou-script.jpg) | ![Users CSV](screenshots/ep1/02-users-csv.jpg) |
| ![Users script](screenshots/ep1/03-users-script.jpg) | ![Result in ADUC](screenshots/ep1/04-result-aduc.jpg) |
| ![New hire](screenshots/ep1/05-new-hire.jpg) | |

## Problems I hit and how I fixed them

**1. "The object name has bad syntax" for half the OUs**

- **Symptom:** the OU script created `_CloudFix`, then failed with *bad syntax* for OUs with one parent and *Directory object not found* for everything below them.
- **Cause:** for an OU with a single parent, PowerShell returned one string instead of an array, so `"OU=_CloudFix" + $root` glued the text together without a comma: `OU=_CloudFixDC=cloud,DC=lab`.
- **Fix:** wrap the result in `@( )` so it is always an array, then `-join ','` adds the comma.

**2. "Access is denied" when creating OUs**

- **Cause:** PowerShell was not started with *Run as administrator*, so User Account Control removed the Domain Admins rights from the session.
- **Fix:** open PowerShell as administrator, and sign out and in again after adding an account to Domain Admins.

**3. Users script found no CSV**

- **Cause:** Notepad saved the file as `users.csv.txt`.
- **Fix:** create the CSV from PowerShell, and the script now stops with a clear message if the file is missing.

**4. Trust relationship error on the client after renaming it**

- **Cause:** the PC was renamed without domain credentials, so the domain still knew it by its old name.
- **Fix:** rename it back, then rename with `Rename-Computer -NewName CFX-WS-001 -DomainCredential CLOUD\Administrator -Restart`.

## Next episode

Group Policy as code: lock screens, restrictions per department, drive mappings and password policies, created by script and tested with `gpresult`.
