# Labs 11 + 12 — One tool, two shells, one new employee

One small admin tool written twice: scripts/tool.sh (bash, Debian VM) and scripts/tool.ps1 (Windows PowerShell 5.1, Windows 11 VM). It has 4 entries: disk, users, check one account, onboard a new employee.

## 1. How to run it

| # | Entry | bash | PowerShell |
|---|---|---|---|
| 1 | Disk usage | ./scripts/tool.sh disk | .\scripts\tool.ps1 -Action Disk |
| 2 | Who is logged on | ./scripts/tool.sh users | .\scripts\tool.ps1 -Action Users |
| 3 | One account and its groups | ./scripts/tool.sh check dabenova | .\scripts\tool.ps1 -Action Check -UserName dabenova |
| 4 | Onboard a new employee | sudo ./scripts/tool.sh newuser dabenova | .\scripts\tool.ps1 -Action NewUser -UserName dabenova (PowerShell opened as Administrator) |

With no entry both tools show a menu. Help: ./scripts/tool.sh -h and Get-Help .\scripts\tool.ps1 -Examples.

On Windows, scripts are blocked by default, so first: Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass (only for this window).

Exit codes (same in both tools): 0 ok, 1 account does not exist, 2 bad input, 3 account already exists (nothing changed), 4 not run as root / Administrator.

Evidence: session-linux.txt and session-windows.txt (all runs), shellcheck.txt (only "exit 0"), scheduled.txt (cron and Task Scheduler, each with several runs in the log).

## 2. End state

What the account looks like when the tool is done:

| Item | Linux | Windows | Why |
|---|---|---|---|
| Account | dabenova | dabenova | One person, one login name on both systems. The name rule is the same in both tools: ^[a-z][a-z0-9]{2,15}$ |
| Groups | dabenova (own group) + staff | Users + staff | Users: on Windows this is what lets a normal person log on and use the PC. Own group on Linux: files she creates belong to a group only she is in. staff: one shared group for all employees, so shared company folders can be given to staff instead of to each person |
| Administrator rights | not in sudo | not in Administrators | Least privilege. A new employee does not need to install software or change the system, and if her password is stolen the attacker is not admin |
| Home directory | /home/dabenova, mode 750 | created at first logon (C:\Users\dabenova) | 750 = owner everything, group read, others nothing. Other users cannot look into her files |
| Password | set by me, must be changed at first login | the same | I know the first password, so she must replace it with one only she knows |

What the "after" check showed:

- Linux: groups=1001(dabenova),50(staff), no sudo. drwxr-x--- /home/dabenova. chage -l: "password must be changed".
- Windows: Local Group Memberships *staff *Users, no Administrators. Get-LocalUser shows PasswordLastSet empty, which means the password must be changed at the next logon.
- The second newuser on both systems: "account 'dabenova' already exists - nothing changed", exit 3.

Note about staff on Debian: the group already existed (gid 50). On older Debian, staff could write to /usr/local, which is almost root. I checked: here /usr/local is root:root 755, so staff gives no extra rights.

## 3. Which shell was easier

- Disk: bash was easier. df -h is one short command and shows size, used and percent. Get-PSDrive shows used and free in GB but no total and no percent, and it also lists the empty D: and E: drives.
- Users: about the same. who shows where I connected from (my Mac over ssh), quser shows state and idle time. But quser is an old .exe, not a PowerShell command, and it is missing on some Windows editions, so I added a fallback with Get-CimInstance.
- Check: bash was easier. id prints all groups in one line, and chage -l says "password must be changed" in words. In PowerShell, net user prints a long page with the groups at the bottom, and it does not say "must change password" at all. I had to use Get-LocalUser and look for an empty PasswordLastSet.
- New user: bash was shorter. useradd -m -s /bin/bash -G staff creates the account, the home and the group membership in one line. In PowerShell, New-LocalUser does not even put the user in Users, so I needed Add-LocalGroupMember twice, and "must change password" needs the old net user command. PowerShell was better for bad input: ValidateSet refuses a wrong -Action by itself and lists the allowed values, while in bash I wrote that check myself.

## 4. What did not work the first time

- In the PowerShell menu I first saved the choice into $Action. Because $Action has ValidateSet, typing "dsk" in the menu gave a validation error and exit 1 instead of my own message. I fixed it with a separate variable $act.
- A wrong -Action (for example -Action Dsk) is stopped by ValidateSet before my code runs, so it gives PowerShell's own red error and not exit code 2. I kept ValidateSet because the brief asks for it. The same mistake typed in the menu gives my one line and exit 2.
- After a successful run $LASTEXITCODE still showed 2 from the run before, because the script ended without exit. I added exit 0 at the end.
- When I created dabenova on Windows, I pressed Enter at the password prompt and Windows accepted an empty password, because New-LocalUser sets "Password required: No". After the recording I set a real password with Set-LocalUser and ran net user dabenova /logonpasswordchg:yes again, because changing the password clears that flag. Next time the script should refuse a password shorter than 8 characters.
- When I connected from the Mac with ssh, every command printed "setlocale: LC_CTYPE: cannot change locale (UTF-8)". The Mac sends a locale name Debian does not have. export LC_ALL=C.UTF-8 in ~/.bashrc fixed it after login. You can still see two of these lines at the start of session-linux.txt.

## AI declaration

I used Claude as a tutor. It explained the commands. I ran every command myself in my two VMs.
