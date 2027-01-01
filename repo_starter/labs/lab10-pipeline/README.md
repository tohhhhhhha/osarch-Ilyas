# Lab 10 — The fleet report

Pair: worked alone          Driver first half: me
Machine: Windows 11 Pro ARM VM in VMware Fusion on MacBook M2, hostname DESKTOP-5UHTR3O, PowerShell 7.7.1
Date: 2027-01-01

## How to run it

You need PowerShell 7 (pwsh) on Windows. Windows PowerShell 5.1 is not tested.

~~~
pwsh
& '<path to repo>\repo_starter\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
~~~

It works from any folder because the script finds input and output with $PSScriptRoot.
If Windows blocks the script, run this first in the same window:

~~~
Set-ExecutionPolicy -Scope Process Bypass
~~~

The script reads input\staff.csv and input\inventory.csv, adds live data from the machine it runs on, and writes output\fleet-clean.csv and output\fleet-report.html.

## What was wrong with the input

The command numbers are from Step 2 in "What I did".

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Same EmployeeId twice: E1007 is an exact copy, E1015 is the same person in small letters with a space at the end | command 2 | 2 | trims and lowercases first, then keeps the first row for each EmployeeId and drops the rest |
| Department written many ways: IT, it, I.T., Information Technology, FIN, Finance, finance, HR, Human Resources, sales with a space | command 3 | 13 | a lookup table turns every spelling into one name: IT, Finance, HR, Sales, Logistics |
| Empty field: E1014 has no Hostname, Arman Dzhaksybekov has no EmployeeId, E1017 has no Department | command 4 | 3 | flags the row with "missing (field)" |
| HireDate not yyyy-MM-dd: E1003, E1009, E1020 are dd.MM.yyyy, E1011 is 03/04/2023 | command 5 | 4 | dd.MM.yyyy is changed to yyyy-MM-dd. 03/04/2023 can be 3 April or 4 March, so I flag it and do not guess |
| Date that does not exist: E1018 2023-02-30 | command 6 | 1 | flags the row with "bad hire date" |
| Extra spaces: E1006, E1011, E1015 | command 7 | 3 | Trim() on every field |
| Email with capital letters: E1009 | command 8 | 1 | makes email lowercase |
| Hostname not in inventory: ALM-SAL-04, ALM-FIN-05, ALM-HR-03, and DESKTOP-5UHTR3O | command 9 | 4 | my own machine gets live data from the script, the other 3 are flagged with "no machine report" |
| Machine with no owner: ALM-OLD-07 (admin), ALM-MTG-01 (meeting room) | command 10 | 2 | shown in the "Machines with no owner" part of the report |

For Department, 13 is the number of rows that were not already written the right way.

## Rows

- Rows in: 25
- Duplicates removed: 2
- Rows flagged: 6
- Rows OK: 17
- Check: 25 = 17 OK + 6 flagged + 2 duplicates

## What I did

Step 1. Installed PowerShell 7 and checked the version.

~~~
winget install --id Microsoft.PowerShell -e
pwsh
$PSVersionTable.PSVersion
7.7.1
~~~

Step 2. Looked at the data before writing the script. Full output is in evidence/step2-notes.txt.

~~~
# 1 read both files
$s = Import-Csv .\input\staff.csv
$inv = Import-Csv .\input\inventory.csv
# 2 duplicates
$s | Group-Object EmployeeId | Where-Object Count -gt 1 | Select-Object Count, Name
# 3 department spellings
$s | Group-Object Department -CaseSensitive | Select-Object Count, @{n='Value';e={"'$($_.Name)'"}}
# 4 empty fields
$s | Where-Object { -not $_.EmployeeId -or -not $_.FullName -or -not $_.Department -or -not $_.HireDate -or -not $_.Hostname } | Select-Object EmployeeId, FullName, Department, Hostname, HireDate
# 5 dates in a different format
$s | Where-Object HireDate -notmatch '^\d{4}-\d{2}-\d{2}$' | Select-Object EmployeeId, HireDate
# 6 dates that look right but do not exist
$s | Where-Object { $d = [datetime]::MinValue; $_.HireDate -match '^\d{4}-\d{2}-\d{2}$' -and -not [datetime]::TryParseExact($_.HireDate, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, 'None', [ref]$d) } | Select-Object EmployeeId, HireDate
# 7 extra spaces
$s | Where-Object { $_.FullName -ne $_.FullName.Trim() -or $_.Department -ne $_.Department.Trim() -or $_.Email -ne $_.Email.Trim() } | Select-Object EmployeeId, @{n='FullName';e={"'$($_.FullName)'"}}, @{n='Department';e={"'$($_.Department)'"}}
# 8 capital letters in email
$s | Where-Object Email -cmatch '[A-Z]' | Select-Object EmployeeId, Email
# 9 hostname in staff but not in inventory
$s | Where-Object { $_.Hostname -and $_.Hostname -notin $inv.Hostname } | Select-Object EmployeeId, FullName, Hostname
# 10 machine in inventory but nobody in staff
$inv | Where-Object Hostname -notin $s.Hostname | Select-Object Hostname, LastUser
~~~

Step 3. Wrote scripts\Get-FleetReport.ps1 in Notepad piece by piece and ran it after every piece: live data from my machine, read, clean, dedup, join on Hostname, flag, filter, export to CSV and HTML.

Step 4. Ran it and opened the report.

~~~
cd C:\lab10\lab10-pipeline
& .\scripts\Get-FleetReport.ps1
start .\output\fleet-report.html
~~~

Step 5. Ran it from another folder to check the paths. Full output is in evidence/step6-notes.txt.

~~~
cd $HOME
& 'C:\lab10\lab10-pipeline\scripts\Get-FleetReport.ps1'
Rows in: 25
  duplicate removed: E1007 Gulnara Zhaksylykova
  duplicate removed: E1015 zarina kenzhebekova
...
Check: 25 = 17 OK + 6 flagged + 2 duplicates
Needs attention:    7 machines
No owner:           2 machines
Written: C:\lab10\lab10-pipeline\output\fleet-clean.csv
Written: C:\lab10\lab10-pipeline\output\fleet-report.html
~~~

## Result

The script works from any folder and the numbers add up: 25 = 17 + 6 + 2.

output/fleet-report.html has:
- a summary (25 in, 2 duplicates, 6 flagged, 17 OK)
- one table per department with the count: Finance (4), HR (2), IT (6), Logistics (2), Sales (3)
- Needs attention (7): machines with less than 10 GB free or more than 30 days uptime
- Machines with no owner (2)
- Flagged rows (6) with the reason in the Issue column

output/fleet-clean.csv has all 23 rows after dedup with Status OK or FLAGGED and the Issue.

## What did not work the first time

1. I ran `start .\output\fleet-report.html` and got a red error that the file cannot be found. I had not run the script yet, so the file did not exist. I ran the script first and then it opened.
2. Export-Csv printed a yellow warning about -NoTypeInformation. In PowerShell 7 this parameter is obsolete because it is always on. I removed it and the warning was gone.
3. In Step 6 I typed Start-Transcript two times. The second one said the file is used by another process, and at the end Stop-Transcript said nothing is being recorded. I did Step 6 again with only one Start-Transcript.
4. Command 7 showed E1006 Department as 'finance ' but in the file it is ' finance ' with spaces on both sides. Import-Csv removes the space at the start of a field without quotes but keeps the space at the end. The script trims both sides, so it does not matter.

## Evidence

- [evidence/step2-notes.txt](evidence/step2-notes.txt) shows how I found every problem in the table
- [evidence/step6-notes.txt](evidence/step6-notes.txt) shows the run from C:\Users\student with the same numbers
- [output/fleet-clean.csv](output/fleet-clean.csv) is the clean list
- [output/fleet-report.html](output/fleet-report.html) is the report

## AI use

I used Claude (AI). It explained the commands, gave me the script in small pieces that I pasted and ran one by one, and helped me write this README. I checked all numbers myself in the output.
