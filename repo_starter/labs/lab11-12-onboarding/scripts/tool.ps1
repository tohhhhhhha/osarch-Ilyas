<#
.SYNOPSIS
    Small admin tool: disk, logged-on users, check an account, onboard a new employee.
.DESCRIPTION
    With no -Action the tool shows a menu. With -Action it runs that entry once and exits.
    Bad input gives one line and exit code 2.
.PARAMETER Action
    Disk, Users, Check or NewUser.
.PARAMETER UserName
    Account name for Check and NewUser: 3-16 lowercase letters or digits, starting with a letter.
.EXAMPLE
    .\tool.ps1 -Action Disk
.EXAMPLE
    .\tool.ps1 -Action Check -UserName dabenova
.EXAMPLE
    .\tool.ps1 -Action NewUser -UserName dabenova
    Run in PowerShell opened as Administrator.
#>
param(
    [ValidateSet('Disk','Users','Check','NewUser')]
    [string]$Action,
    [string]$UserName
)

$ErrorActionPreference = 'Stop'

# one line a person can act on, exit code 2
function Fail($msg) {
    Write-Host "tool.ps1: $msg"
    exit 2
}

function Assert-UserName($name) {
    if ([string]::IsNullOrEmpty($name)) {
        Fail "give a user name, for example: .\tool.ps1 -Action Check -UserName dabenova"
    }
    if ($name -cnotmatch '^[a-z][a-z0-9]{2,15}$') {
        Fail "user name must be 3-16 lowercase letters or digits, got '$name'"
    }
}

# ---------- entry 1 ----------
function Show-Disk {
    Get-PSDrive -PSProvider FileSystem | Format-Table -AutoSize
}

# ---------- entry 2 ----------
function Show-Users {
    if (Get-Command quser -ErrorAction SilentlyContinue) {
        quser
    } else {
        Write-Host "quser is not available on this Windows edition, using CIM instead:"
        (Get-CimInstance Win32_ComputerSystem).UserName
    }
}

# ---------- entry 3 ----------
function Show-Account($name) {
    if (-not (Get-LocalUser -Name $name -ErrorAction SilentlyContinue)) {
        Write-Host "tool.ps1: account '$name' does not exist"
        exit 1
    }
    net user $name
    Get-LocalUser -Name $name | Format-List Name, Enabled, PasswordLastSet, PasswordExpires
}

# ---------- entry 4 ----------
function New-Employee($name) {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host "tool.ps1: NewUser needs PowerShell opened as Administrator"
        exit 4
    }
    if (Get-LocalUser -Name $name -ErrorAction SilentlyContinue) {
        Write-Host "tool.ps1: account '$name' already exists - nothing changed"
        exit 3
    }
    if (-not (Get-LocalGroup -Name staff -ErrorAction SilentlyContinue)) {
        New-LocalGroup -Name staff -Description 'Company staff' | Out-Null
    }
    $pw = Read-Host -AsSecureString "First password for $name"
    New-LocalUser -Name $name -Password $pw | Out-Null
    Add-LocalGroupMember -Group Users -Member $name
    Add-LocalGroupMember -Group staff -Member $name
    net user $name /logonpasswordchg:yes | Out-Null
    Write-Host "tool.ps1: account '$name' created, password must be changed at first logon"
}

# ---------- run one entry ----------
function Invoke-Entry($act, $name) {
    switch ($act) {
        'Disk'    { Show-Disk }
        'Users'   { Show-Users }
        'Check'   { Assert-UserName $name; Show-Account $name }
        'NewUser' { Assert-UserName $name; New-Employee $name }
        default   { Fail "'$act' is not an entry. Use Disk, Users, Check or NewUser." }
    }
}
# ---------- main ----------
try {
    $act  = $Action
    $name = $UserName
    if (-not $act) {
        Write-Host "1) Disk   2) Users   3) Check   4) NewUser   q) Quit"
        $choice = Read-Host "Choose"
        switch ($choice) {
            '1' { $act = 'Disk' }
            '2' { $act = 'Users' }
            '3' { $act = 'Check' }
            '4' { $act = 'NewUser' }
            'q' { exit 0 }
            default { $act = $choice }
        }
        if (($act -eq 'Check' -or $act -eq 'NewUser') -and -not $name) {
            $name = Read-Host "User name"
        }
    }
    Invoke-Entry $act $name
    exit 0
}
catch {
    Write-Host "tool.ps1: $($_.Exception.Message)"
    exit 1
}
