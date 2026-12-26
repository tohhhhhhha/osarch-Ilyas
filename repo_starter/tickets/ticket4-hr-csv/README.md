# Ticket 4 — HR staff report script

## 1. What was asked

> From: Aliya B. (HR)
>
> Subject: staff list
>
> Attached is our staff list. I need it by department with totals, and some people are in there twice I think. Also the names look strange in some places. Could you just clean it up? We will need this every month from now on.

## 2. What was actually needed

The email is short. Aliya noticed two things: some people are there twice, and the names look strange. When I opened staff-raw.csv (47 rows) I found more problems, and some of them break the thing she actually asked for.

What the request left out:

- "Every month from now on" is the most important part. She does not need one clean file, she needs a tool that HR can run next month on a new file, on their own computer, without me. So the file paths must be parameters, nothing from my computer can be inside the script, it must work on normal Windows PowerShell 5.1 with Kazakh letters, and bad rows must not crash it.
- "By department with totals" does not work on this file until the departments are fixed. One department is written in many ways: Ops, ops, operations; IT, it, I.T., Information Technology; FIN; hr, Human Resources; SALES, "Sales " with a space. Without fixing this, Operations would be split into 3 or 4 groups and every total would be wrong. She did not mention departments at all.
- "Totals" of what? Number of people or salary? Not said.
- "In there twice": how do I know it is the same person? The copies have the same email but with capital letters or a space (A.Nurlanova@ and a.nurlanova@), so a simple comparison finds nothing. After making emails lower case and removing spaces I found 5 duplicates (IDs 1001, 1011, 1033, 1020, 1005).
- Hire dates are written in 3 different formats (2021-03-15, 15.03.2021, 3/15/2021) and one date does not exist (31.02.2023). Not mentioned.
- The file is UTF-8 with Kazakh letters. PowerShell 5.1 reads files as ANSI by default, so without -Encoding UTF8 all names break (same problem as Lab 5).

Where the request is wrong:

- "Could you just clean it up?" assumes everything can be fixed. It cannot. Row 1039 has no email, 1040 has no department, 1041 has no name, and 1042 is a test record (test@company.kz) with an impossible date. If I guess a department for 1040, the totals look correct but they are wrong. So these rows are flagged and shown to HR, not guessed and not deleted.
- "The names look strange" is the smallest problem. The departments are the real problem, because they break the totals.

What I would ask Aliya:

1. Totals of what: number of people, salary, or both?
2. Is 4/12/2022 the 12th of April or the 4th of December?
3. If the same person is in the file twice with different data, which row is correct?
4. Can I delete the test record (ID 1042)?
5. What is the department of ID 1040, the email of ID 1039 and the name of ID 1041?
6. Who will run this every month, and on what computer?
7. Who will see the report? It contains salaries.

What I assumed instead:

- Totals = number of people and total salary for each department, counting only the good rows.
- Same person = same email after lower case and trim. I keep the first row.
- Dates with / are US format (month/day), because 8/19/2024, 2/14/2021, 7/14/2023 and 9/30/2016 only work that way. 4/12/2022 and 12/1/2018 could be both, so HR should check them.
- Rows I cannot fix are kept, marked FLAGGED with the reason, counted, and not included in the totals.
- HR has a normal Windows 10/11 computer with nothing extra installed.

## 3. What I did

I wrote Build-StaffReport.ps1 in Notepad in my Windows 11 VM, in 10 small parts. After every part I ran it and checked the numbers:

1. Help block and two parameters, InputPath and OutputDir. If the file does not exist, it prints "Input file not found" and exits with code 1.
2. Read the CSV with Import-Csv -Encoding UTF8: 47 rows.
3. Fixed names (extra spaces, Title Case): 12 names changed.
4. Cleaned emails and removed duplicates: 5 removed, 42 left.
5. Fixed department names with a hashtable of all the variants: 5 departments left.
6. Changed all dates to yyyy-MM-dd: 1 date could not be read (31.02.2023).
7. Checked every row and marked it OK or FLAGGED, with the reason in an Issues column.
8. Saved output/staff-clean.csv (UTF-8 with BOM so Excel shows the Kazakh letters).
9. Made output/staff-report.html: summary, totals by department, one table per department, and a "Flagged - needs HR" table.
10. Printed a summary at the end: rows in, duplicates removed, clean rows, flagged rows with reasons.

### How to run

Windows 10/11, nothing to install. Put the script and the CSV in a folder, open that folder in File Explorer, click the address bar, type powershell and press Enter. Then:

~~~
powershell -ExecutionPolicy Bypass -File .\Build-StaffReport.ps1 -InputPath .\staff-raw.csv -OutputDir .\out
~~~

-InputPath is the path to the CSV (it can be in any folder). -OutputDir is where the results go; it is created if it does not exist. -ExecutionPolicy Bypass is only for this one run, because Windows blocks scripts by default.

Help: Get-Help .\Build-StaffReport.ps1 -Full

### Partner run (for evidence/run-on-another-machine.txt)

Run these two commands in the same folder, then send back run-on-another-machine.txt:

~~~
"PROVES: Build-StaffReport.ps1 runs on a computer that is not the author's, run by another person from this README. Machine: $env:COMPUTERNAME | User: $env:USERNAME | PowerShell $($PSVersionTable.PSVersion) | Culture: $((Get-Culture).Name) | $(Get-Date)" | Out-File .\run-on-another-machine.txt -Encoding UTF8
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-StaffReport.ps1 -InputPath .\staff-raw.csv -OutputDir .\out 2>&1 | Out-File .\run-on-another-machine.txt -Encoding UTF8 -Append
~~~

### Decisions

- How to find duplicates. I could use the name, the EmployeeID or the email. Name is bad: names were messy and two different people can have the same name. EmployeeID would also work in this file, because the copies have the same ID. I chose email, because it is unique for each person and it is what the brief asked for. The cost: a row with no email (1039) cannot be checked, and a person who changed email would be counted twice.
- What to do with rows I cannot fix. I could delete them, put them in a separate file, or keep them in the same CSV with a Status column. Deleting is not allowed and loses real people. A separate file is cleaner, but HR could easily miss it. I kept them in the same CSV with Status = FLAGGED and the reason, and they also have their own table in the HTML report. The cost: anyone who uses the CSV must filter by Status = OK.
- Guess or flag. For 1040 I could guess the department from the job title. I did not, because a wrong guess makes the totals wrong and nobody would notice.
- How to make the HTML. I could build every tag by hand or use ConvertTo-Html. I used ConvertTo-Html: it is much shorter and it escapes special characters itself. The cost: less control over how the page looks, but it is readable, which is what was asked.
- Messages to the console. I used Write-Host. It is simple, but it does not go into a file with a normal > redirect (see section 5).

Why it should work on another machine:

- No paths from my computer inside the script, all paths come from parameters.
- -Encoding UTF8 when reading, UTF-8 with BOM when writing.
- Only English letters inside the .ps1 file, so PowerShell 5.1 reads the script correctly.
- Dates are read with InvariantCulture and exact formats, so the result does not depend on the computer's language settings.

## 4. Evidence

Every file in evidence/ starts with a PROVES line and the command that made it.

- evidence/get-help-output.txt: Get-Help shows my help text (synopsis, description, both parameters, example).
- evidence/missing-file-error.txt: run with a file that does not exist. One line "Input file not found", exit code 1, no stack trace.
- evidence/run-on-another-machine.txt: my partner ran the script on her own laptop from this README. The first line shows her computer name, user, PowerShell version and language.
- evidence/missing-column-error.txt: the Email column renamed to Mail. One line "Missing column(s) in input file: Email", exit code 1, nothing written.
- output/staff-clean.csv and output/staff-report.html: the results.

Summary from my run:

~~~
Rows in:            47
Duplicates removed: 5
Clean rows:         38
Flagged rows:       4
  ID 1039: missing email
  ID 1040: missing department
  ID 1041: missing name
  ID 1042: test record; bad hire date 31.02.2023
~~~

Clean rows by department: Finance 7, HR 7, IT 10, Operations 7, Sales 7.

Peer run and review: Azat Zhansaya ran my script on her own laptop (DESKTOP-95N90DT, Windows PowerShell 5.1.26100, Russian regional settings ru-RU) using only this README. She got the same numbers: 47 rows in, 5 duplicates removed, 38 clean, 4 flagged, and the Kazakh letters were correct. Her output is evidence/run-on-another-machine.txt.

She also tried to break the script and found three problems. What I did with them:

1. A renamed column (Email -> Mail) gave many red errors, exit code 0 and a false "Written". Fixed: the script now checks the column names right after Import-Csv and stops with one line and exit code 1 (evidence/missing-column-error.txt).
2. A second row with the same email but a different salary was removed as a normal duplicate, with no warning. Not fixed yet, see section 5.
3. With Russian settings, Excel opened the CSV in one column, because Russian Excel expects ; and not ,. Fixed: ConvertTo-Csv -UseCulture, so the separator comes from the Windows settings of the computer that runs the script. The cost: the file is different on different computers (comma on mine, semicolon on hers).

Her run was before these fixes. After the fixes I ran the script on the HR file again and got the same 47 / 5 / 38 / 4.

## 5. What I would do differently

- Flag duplicates that are not really the same. My partner showed that a second row with the same email but a different salary is removed with no warning. Next time I would compare the two rows and flag the pair for HR instead of silently keeping the first one.
- I would use VS Code instead of Notepad. A few times I ran the old version because I forgot to save.
- I used Write-Host for the output. Write-Host does not go into a file with a normal > redirect, so making the evidence files was harder: I had to start a new powershell process and use 2>&1. Next time I would use Write-Output.
- I would look at all the data first, before writing code. I found the problems one by one while writing the script.
- Duplicates are found only by email. If a person changed their email they would be counted twice. Next time I would also warn when the same EmployeeID appears with different emails.

## AI declaration

I used Claude as a tutor. It explained the PowerShell commands.
