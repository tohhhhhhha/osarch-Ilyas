<#
.SYNOPSIS
    Joins the staff list to machine reports and builds a fleet report.
.DESCRIPTION
    Reads input\staff.csv and input\inventory.csv, adds live data from this machine,
    cleans the staff list and writes output\fleet-clean.csv and output\fleet-report.html.
.EXAMPLE
    & 'C:\lab10\lab10-pipeline\scripts\Get-FleetReport.ps1'
#>

# --- paths: always built from the folder of this script ---
$root   = Split-Path -Parent $PSScriptRoot
$inDir  = Join-Path $root 'input'
$outDir = Join-Path $root 'output'

# --- Step 1: live data from this machine ---
$os   = Get-CimInstance Win32_OperatingSystem
$cs   = Get-CimInstance Win32_ComputerSystem
$disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$live = [PSCustomObject]@{
    Hostname   = $env:COMPUTERNAME
    OS         = "$($os.Caption) $($os.Version)"
    MemoryGB   = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    FreeDiskGB = [math]::Round($disk.FreeSpace / 1GB, 1)
    UptimeDays = [math]::Round((Get-Uptime).TotalDays, 1)
    LastUser   = $cs.UserName
    ReportedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm')
}

# --- read the input ---
$staffRaw  = @(Import-Csv -LiteralPath (Join-Path $inDir 'staff.csv'))
$inventory = @(Import-Csv -LiteralPath (Join-Path $inDir 'inventory.csv')) + $live
Write-Host "Rows in: $($staffRaw.Count)"

# --- Step 3a: trim everything, e-mail in lower case ---
$trimmed = foreach ($r in $staffRaw) {
    [PSCustomObject]@{
        EmployeeId = "$($r.EmployeeId)".Trim()
        FullName   = "$($r.FullName)".Trim()
        Department = "$($r.Department)".Trim()
        Email      = "$($r.Email)".Trim().ToLowerInvariant()
        Hostname   = "$($r.Hostname)".Trim()
        HireDate   = "$($r.HireDate)".Trim()
    }
}

# --- Step 3b: duplicate EmployeeId, keep the first ---
$seen   = @{}
$unique = @()
$dupes  = 0
foreach ($r in $trimmed) {
    if ($r.EmployeeId -and $seen.ContainsKey($r.EmployeeId)) {
        $dupes++
        Write-Host "  duplicate removed: $($r.EmployeeId) $($r.FullName)"
        continue
    }
    if ($r.EmployeeId) { $seen[$r.EmployeeId] = $true }
    $unique += $r
}
Write-Host "Duplicates removed: $dupes"
Write-Host "Rows after dedup: $($unique.Count)"

# --- Step 3c + 4: departments, dates, empty fields, join to the machine ---
$deptMap = @{
    'it' = 'IT'; 'i.t.' = 'IT'; 'information technology' = 'IT'
    'finance' = 'Finance'; 'fin' = 'Finance'
    'hr' = 'HR'; 'human resources' = 'HR'
    'sales' = 'Sales'
    'logistics' = 'Logistics'
}
$machines = @{}
foreach ($m in $inventory) { $machines[$m.Hostname] = $m }
$culture = [cultureinfo]::InvariantCulture
$formats = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy')

$people = foreach ($r in $unique) {
    $issues = @()
    foreach ($f in 'EmployeeId', 'FullName', 'Department', 'HireDate', 'Hostname') {
        if (-not $r.$f) { $issues += "missing $f" }
    }
    $dept = $r.Department
    if ($dept) {
        $key = $dept.ToLowerInvariant()
        if ($deptMap.ContainsKey($key)) { $dept = $deptMap[$key] } else { $issues += "unknown department '$dept'" }
    }
    $date = $r.HireDate
    if ($date) {
        $d = [datetime]::MinValue
        if ([datetime]::TryParseExact($date, $formats, $culture, [System.Globalization.DateTimeStyles]::None, [ref]$d)) {
            $date = $d.ToString('yyyy-MM-dd')
        } else {
            $issues += "bad hire date '$date'"
        }
    }
    $m = $null
    if ($r.Hostname) {
        $m = $machines[$r.Hostname]
        if (-not $m) { $issues += 'no machine report' }
    }
    [PSCustomObject]@{
        EmployeeId = $r.EmployeeId
        FullName   = $r.FullName
        Department = $dept
        Email      = $r.Email
        Hostname   = $r.Hostname
        HireDate   = $date
        OS         = $m.OS
        MemoryGB   = $m.MemoryGB
        FreeDiskGB = $m.FreeDiskGB
        UptimeDays = $m.UptimeDays
        Status     = if ($issues) { 'FLAGGED' } else { 'OK' }
        Issue      = $issues -join '; '
    }
}
$flagged = @($people | Where-Object Status -eq 'FLAGGED')
$ok      = @($people | Where-Object Status -eq 'OK')
Write-Host "Rows flagged: $($flagged.Count)"
Write-Host "Rows OK:      $($ok.Count)"
# --- Step 4: needs attention, machines with no owner, groups ---
$attention = @($inventory | Where-Object { [double]$_.FreeDiskGB -lt 10 -or [double]$_.UptimeDays -gt 30 } |
    Sort-Object Hostname |
    Select-Object Hostname, OS, FreeDiskGB, UptimeDays, LastUser)
$owned   = @($people | Where-Object Hostname | ForEach-Object Hostname)
$noOwner = @($inventory | Where-Object { $_.Hostname -notin $owned } |
    Select-Object Hostname, OS, LastUser, ReportedAt)
$groups  = @($ok | Sort-Object Department, FullName | Group-Object Department)

# --- Step 5: export ---
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$csvPath  = Join-Path $outDir 'fleet-clean.csv'
$htmlPath = Join-Path $outDir 'fleet-report.html'
$people | Sort-Object Department, FullName |
    Export-Csv -LiteralPath $csvPath -Encoding utf8BOM

$summary = [PSCustomObject]@{
    'Rows in'            = $staffRaw.Count
    'Duplicates removed' = $dupes
    'Rows flagged'       = $flagged.Count
    'Rows OK'            = $ok.Count
}
$body  = @('<h1>Fleet report</h1>')
$body += $summary | ConvertTo-Html -Fragment -As List -PreContent '<h2>Summary</h2>'
foreach ($g in $groups) {
    $body += $g.Group | Select-Object EmployeeId, FullName, Email, Hostname, HireDate, OS, MemoryGB, FreeDiskGB, UptimeDays |
        ConvertTo-Html -Fragment -PreContent "<h2>$($g.Name) ($($g.Count))</h2>"
}
$body += $attention | ConvertTo-Html -Fragment -PreContent "<h2>Needs attention ($($attention.Count)): less than 10 GB free or more than 30 days uptime</h2>"
$body += $noOwner | ConvertTo-Html -Fragment -PreContent "<h2>Machines with no owner ($($noOwner.Count))</h2>"
$body += $flagged | Select-Object EmployeeId, FullName, Department, Hostname, HireDate, Issue |
    ConvertTo-Html -Fragment -PreContent "<h2>Flagged rows ($($flagged.Count))</h2>"
$head = '<meta charset="utf-8"><title>Fleet report</title><style>body{font-family:Segoe UI,Arial,sans-serif;margin:2em} table{border-collapse:collapse;margin-bottom:1.5em} th,td{border:1px solid #999;padding:4px 8px} th{background:#eee}</style>'
ConvertTo-Html -Head $head -Body $body | Out-File -LiteralPath $htmlPath -Encoding utf8BOM

Write-Host ''
Write-Host '===== SUMMARY ====='
Write-Host "Rows in:            $($staffRaw.Count)"
Write-Host "Duplicates removed: $dupes"
Write-Host "Rows flagged:       $($flagged.Count)"
Write-Host "Rows OK:            $($ok.Count)"
Write-Host "Check: $($staffRaw.Count) = $($ok.Count) OK + $($flagged.Count) flagged + $dupes duplicates"
Write-Host "Needs attention:    $($attention.Count) machines"
Write-Host "No owner:           $($noOwner.Count) machines"
Write-Host "Written: $csvPath"
Write-Host "Written: $htmlPath"

