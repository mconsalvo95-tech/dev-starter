# Windows C: disk audit — run in PowerShell (Admin optional but recommended)
# Usage: powershell -ExecutionPolicy Bypass -File .\Windows-Disk-Audit.ps1
# Optional: -TopFolders 40 -ExportCsv "C:\Users\Public\disk-audit.csv"

param(
    [int]$TopFolders = 35,
    [string]$ExportCsv = ""
)

$ErrorActionPreference = "SilentlyContinue"
function Format-SizeGB([long]$bytes) {
    if ($bytes -lt 1MB) { return "{0:N2} MB" -f ($bytes / 1MB) }
    return "{0:N2} GB" -f ($bytes / 1GB)
}

function Get-FolderSize([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return $null }
  try {
    $sum = (Get-ChildItem -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue |
      Measure-Object -Property Length -Sum).Sum
    return [long]$sum
  } catch { return $null }
}

Write-Host "`n=== C: drive summary ===" -ForegroundColor Cyan
$vol = Get-Volume -DriveLetter C
$used = ($vol.Size - $vol.SizeRemaining)
Write-Host ("Total: {0}  |  Used: {1}  |  Free: {2}  ({3:N1}% used)" -f `
    (Format-SizeGB $vol.Size), (Format-SizeGB $used), (Format-SizeGB $vol.SizeRemaining), (100 * $used / $vol.Size))

Write-Host "`n=== Top-level folders on C:\ (can take a few minutes) ===" -ForegroundColor Cyan
$rootDirs = Get-ChildItem -Path C:\ -Directory -Force -ErrorAction SilentlyContinue
$rootSizes = foreach ($d in $rootDirs) {
    Write-Host ("  Scanning {0}..." -f $d.FullName) -ForegroundColor DarkGray
    $sz = Get-FolderSize $d.FullName
    if ($null -ne $sz) {
        [PSCustomObject]@{ Path = $d.FullName; SizeBytes = $sz; SizeGB = [math]::Round($sz / 1GB, 2) }
    }
}
$rootSizes | Sort-Object SizeBytes -Descending | Format-Table Path, SizeGB -AutoSize

Write-Host "`n=== Installed programs (Add/Remove Programs) by reported size ===" -ForegroundColor Cyan
$uninstallPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$programs = foreach ($key in $uninstallPaths) {
    Get-ItemProperty $key -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -and ($_.SystemComponent -ne 1) } |
    Select-Object DisplayName, Publisher,
        @{ N = 'SizeMB'; E = {
            if ($_.EstimatedSize) { [math]::Round($_.EstimatedSize / 1024, 1) } # Registry often KB -> MB
            else { $null }
        }},
        InstallLocation, UninstallString
}
$programsWithSize = $programs | Where-Object { $_.SizeMB -gt 0 } | Sort-Object SizeMB -Descending
$programsWithSize | Select-Object -First 40 DisplayName, Publisher, SizeMB, InstallLocation | Format-Table -AutoSize
Write-Host ("(Registry size missing for many apps; see folder scan below.)")

$scanRoots = @(
    "${env:ProgramFiles}",
    "${env:ProgramFiles(x86)}",
    "$env:LOCALAPPDATA\Programs",
    "$env:APPDATA",
    "$env:LOCALAPPDATA",
    "C:\ProgramData",
    "C:\Users"
)
Write-Host "`n=== Largest subfolders under common install locations (top $TopFolders) ===" -ForegroundColor Cyan
$folderRows = [System.Collections.Generic.List[object]]::new()
foreach ($root in $scanRoots | Where-Object { $_ -and (Test-Path $_) }) {
    Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $sz = Get-FolderSize $_.FullName
        if ($sz -and $sz -gt 50MB) {
            $folderRows.Add([PSCustomObject]@{
                Parent   = $root
                Folder   = $_.Name
                FullPath = $_.FullName
                SizeGB   = [math]::Round($sz / 1GB, 2)
                SizeBytes = $sz
            })
        }
    }
}
$folderRows | Sort-Object SizeBytes -Descending | Select-Object -First $TopFolders FullPath, SizeGB |
    Format-Table -AutoSize

Write-Host "`n=== Common heavy hitters (quick check) ===" -ForegroundColor Cyan
$special = @(
    "C:\Windows\WinSxS",
    "C:\`$Recycle.Bin",
    "C:\hiberfil.sys",
    "C:\pagefile.sys",
    "$env:LOCALAPPDATA\Docker",
    "$env:LOCALAPPDATA\Packages",
    "$env:USERPROFILE\.gradle",
    "$env:USERPROFILE\.nuget",
    "$env:USERPROFILE\.cache",
    "$env:USERPROFILE\Downloads",
    "$env:USERPROFILE\Videos",
    "$env:USERPROFILE\OneDrive",
    "C:\Program Files\Docker",
    "C:\Program Files\Microsoft SQL Server",
    "C:\Program Files (x86)\Steam",
    "C:\Program Files\Epic Games",
    "C:\Program Files\EA Games",
    "C:\XboxGames",
    "C:\Program Files\Android",
    "$env:LOCALAPPDATA\Android",
    "$env:USERPROFILE\AppData\Local\Google\Chrome\User Data",
    "$env:APPDATA\Spotify",
    "C:\ProgramData\Package Cache"
)
foreach ($p in $special) {
    if (Test-Path -LiteralPath $p) {
        $item = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
        if ($item.PSIsContainer) {
            $sz = Get-FolderSize $p
            if ($sz) { Write-Host ("  {0,-55} {1}" -f $p, (Format-SizeGB $sz)) }
        } else {
            Write-Host ("  {0,-55} {1}" -f $p, (Format-SizeGB $item.Length))
        }
    }
}

Write-Host "`n=== WSL virtual disks ===" -ForegroundColor Cyan
$wslBase = "$env:LOCALAPPDATA\Packages"
Get-ChildItem -Path $wslBase -Recurse -Filter "ext4.vhdx" -ErrorAction SilentlyContinue |
    Select-Object FullName, @{ N = 'SizeGB'; E = { [math]::Round($_.Length / 1GB, 2) } } |
    Format-Table -AutoSize

Write-Host "`n=== Tips ===" -ForegroundColor Yellow
Write-Host "  Settings > System > Storage > Cleanup recommendations"
Write-Host "  Win+R: cleanmgr   then  cleanmgr /sageset:1 and /sagerun:1 for deeper cleanup"
Write-Host "  Storage Sense: delete temp files; move user folders off C: if needed"
Write-Host "  Uninstall unused games/IDEs; shrink Docker/WSL VHDX if you use those`n"

if ($ExportCsv) {
    $all = @()
    $all += $rootSizes | Select-Object @{N='Category';E={'CRoot'}}, Path, SizeGB, SizeBytes
    $all += $folderRows | Select-Object @{N='Category';E={'AppFolder'}}, FullPath, SizeGB, SizeBytes
    $all | Export-Csv -Path $ExportCsv -NoTypeInformation -Encoding UTF8
    Write-Host "Exported CSV to $ExportCsv" -ForegroundColor Green
}