<#
.SYNOPSIS
    Cleans the HR staff export and builds a report by department.
.DESCRIPTION
    Removes duplicates by email, normalises department names and dates,
    flags records with empty required fields.
.PARAMETER InputPath
    Path to the source CSV.
.PARAMETER OutputDir
    Directory for staff-clean.csv and staff-report.html.
.EXAMPLE
    .\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output
#>
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputDir
)

if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
    Write-Host "Input file not found: $InputPath" -ForegroundColor Red
    exit 1
}

Write-Host "Input file found: $InputPath"

# --- Part 2: read the CSV ---
$rows = @(Import-Csv -LiteralPath $InputPath -Encoding UTF8)
Write-Host "Rows in: $($rows.Count)"

# --- check the columns (peer review fix) ---
if ($rows.Count -eq 0) {
    Write-Host "Input file has no data rows: $InputPath" -ForegroundColor Red
    exit 1
}
$required = @('EmployeeID','FullName','Email','Department','Position','HireDate','Salary')
$have     = @($rows[0].PSObject.Properties.Name)
$missing  = @($required | Where-Object { $have -notcontains $_ })
if ($missing.Count -gt 0) {
    Write-Host "Missing column(s) in input file: $($missing -join ', ')" -ForegroundColor Red
    exit 1
}

# --- Part 3: clean names ---
$textInfo = [System.Globalization.CultureInfo]::InvariantCulture.TextInfo
$namesFixed = 0
foreach ($r in $rows) {
    $old  = $r.FullName
    $name = ($old -replace '\s+', ' ').Trim()
    $r.FullName = $textInfo.ToTitleCase($name.ToLowerInvariant())
    if ($r.FullName -cne $old) {
        $namesFixed++
        Write-Host "  '$old' -> '$($r.FullName)'"
    }
}
Write-Host "Names fixed: $namesFixed"

# --- Part 4: emails and duplicates ---
$seen   = @{}
$unique = @()
$dupes  = 0
foreach ($r in $rows) {
    $r.Email = $r.Email.Trim().ToLowerInvariant()
    if ($r.Email -eq '') {
        $unique += $r
        continue
    }
    if ($seen.ContainsKey($r.Email)) {
        $dupes++
        Write-Host "  duplicate: ID $($r.EmployeeID) $($r.Email) (same as ID $($seen[$r.Email]))"
    } else {
        $seen[$r.Email] = $r.EmployeeID
        $unique += $r
    }
}
Write-Host "Duplicates removed: $dupes"
Write-Host "Rows after dedup: $($unique.Count)"

# --- Part 5: departments ---
$deptMap = @{
    'operations' = 'Operations'; 'ops' = 'Operations'
    'finance'    = 'Finance';    'fin' = 'Finance'
    'it'         = 'IT';         'informationtechnology' = 'IT'
    'sales'      = 'Sales'
    'hr'         = 'HR';         'humanresources' = 'HR'
}
$deptFixed = 0
foreach ($r in $unique) {
    $old = $r.Department
    $key = ($old -replace '[\s\.]', '').ToLowerInvariant()
    if ($deptMap.ContainsKey($key)) {
        $r.Department = $deptMap[$key]
    } else {
        $r.Department = $old.Trim()
    }
    if ($r.Department -cne $old) { $deptFixed++ }
}
Write-Host "Departments fixed: $deptFixed"

# --- Part 6: hire dates ---
$inv      = [System.Globalization.CultureInfo]::InvariantCulture
$formats  = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy', 'M/d/yyyy')
$badDates = 0
foreach ($r in $unique) {
    $raw = $r.HireDate.Trim()
    $d   = [datetime]::MinValue
    if ([datetime]::TryParseExact($raw, $formats, $inv, [System.Globalization.DateTimeStyles]::None, [ref]$d)) {
        $r.HireDate = $d.ToString('yyyy-MM-dd')
    } else {
        $badDates++
        Write-Host "  bad date: ID $($r.EmployeeID) '$raw'"
    }
}
Write-Host "Bad dates: $badDates"

# --- Part 7: flag problem rows (never delete them) ---
$validDepts = @('Finance', 'HR', 'IT', 'Operations', 'Sales')
$final = @()
foreach ($r in $unique) {
    $issues = @()
    if ($r.FullName -eq '') { $issues += 'missing name' }
    if ($r.Email -eq '') { $issues += 'missing email' } elseif ($r.Email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $issues += 'bad email' }
    if ($r.Email -like 'test@*') { $issues += 'test record' }
    if ($r.Department -eq '') { $issues += 'missing department' } elseif ($validDepts -notcontains $r.Department) { $issues += 'unknown department' }
    $d = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($r.HireDate, 'yyyy-MM-dd', $inv, [System.Globalization.DateTimeStyles]::None, [ref]$d)) { $issues += "bad hire date $($r.HireDate)" }
    if ($r.Salary.Trim() -notmatch '^\d+$') { $issues += 'bad salary' }

    if ($issues.Count -gt 0) { $status = 'FLAGGED' } else { $status = 'OK' }

    $final += [pscustomobject]@{
        EmployeeID = $r.EmployeeID
        FullName   = $r.FullName
        Email      = $r.Email
        Department = $r.Department
        Position   = $r.Position.Trim()
        HireDate   = $r.HireDate
        Salary     = $r.Salary.Trim()
        Status     = $status
        Issues     = $issues -join '; '
    }
}
$final   = @($final | Sort-Object { [int]$_.EmployeeID })
$flagged = @($final | Where-Object { $_.Status -eq 'FLAGGED' })
Write-Host "Clean rows: $($final.Count - $flagged.Count)"
Write-Host "Flagged rows: $($flagged.Count)"


# --- Part 8: write the clean CSV ---
if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir | Out-Null
}
$outDir   = (Resolve-Path -LiteralPath $OutputDir).Path
$csvPath  = Join-Path $outDir 'staff-clean.csv'
$utf8Bom  = New-Object System.Text.UTF8Encoding($true)
$csvLines = $final | ConvertTo-Csv -NoTypeInformation -UseCulture
[System.IO.File]::WriteAllLines($csvPath, $csvLines, $utf8Bom)
Write-Host "Written: $csvPath"

# --- Part 9: HTML report ---
$ok = @($final | Where-Object { $_.Status -eq 'OK' })

$totals = @($ok | Group-Object Department | Sort-Object Name | ForEach-Object {
    [pscustomobject]@{
        Department  = $_.Name
        Headcount   = $_.Count
        TotalSalary = ($_.Group | Measure-Object -Property Salary -Sum).Sum
    }
})
$totals += [pscustomobject]@{
    Department  = 'TOTAL'
    Headcount   = $ok.Count
    TotalSalary = ($ok | Measure-Object -Property Salary -Sum).Sum
}

$body = @()
$body += '<h1>Staff report</h1>'
$body += "<p>Rows in: $($rows.Count) | Duplicates removed: $dupes | Clean rows: $($ok.Count) | Flagged rows: $($flagged.Count)</p>"
$body += $totals | ConvertTo-Html -Fragment -PreContent '<h2>Totals by department</h2>'
foreach ($g in ($ok | Group-Object Department | Sort-Object Name)) {
    $body += $g.Group | Select-Object EmployeeID, FullName, Email, Position, HireDate, Salary |
        ConvertTo-Html -Fragment -PreContent "<h2>$($g.Name) ($($g.Count))</h2>"
}
$body += $flagged | Select-Object EmployeeID, FullName, Email, Department, HireDate, Issues |
    ConvertTo-Html -Fragment -PreContent '<h2>Flagged - needs HR</h2>'

$head = '<meta charset="utf-8"><title>Staff report</title><style>table{border-collapse:collapse} th,td{border:1px solid #999;padding:4px 8px} th{background:#eee}</style>'
$page = ConvertTo-Html -Head $head -Body $body
$htmlPath = Join-Path $outDir 'staff-report.html'
[System.IO.File]::WriteAllLines($htmlPath, $page, $utf8Bom)
Write-Host "Written: $htmlPath"

# --- Part 10: summary ---
Write-Host ''
Write-Host '===== SUMMARY ====='
Write-Host "Rows in:            $($rows.Count)"
Write-Host "Duplicates removed: $dupes"
Write-Host "Clean rows:         $($ok.Count)"
Write-Host "Flagged rows:       $($flagged.Count)"
foreach ($p in $flagged) {
    Write-Host "  ID $($p.EmployeeID): $($p.Issues)"
}
Write-Host "Clean CSV:   $csvPath"
Write-Host "HTML report: $htmlPath"
exit 0