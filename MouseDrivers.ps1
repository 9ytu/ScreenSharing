$username = $env:USERNAME

function Get-LatestFile($path, $pattern = "*.*") {
    $files = Get-ChildItem -Path $path -Filter $pattern -ErrorAction SilentlyContinue
    if ($files) {
        return $files | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    }
    return $null
}

function Is-RecentModification($modTime, $hours = 6) {
    return ((Get-Date) - $modTime).TotalHours -le $hours
}

function Scan-SteelSeries {
    $paths = @(
        "C:\Users\$username\AppData\Roaming\steelseries-engine-3-client",
        "C:\Users\$username\AppData\Roaming\steelseries-gg-client"
    )
    foreach ($base in $paths) {
        if (Test-Path $base) {
            $file = Get-LatestFile $base "*.log"
            if ($file) {
                return @{ Driver="SteelSeries Engine"; Path=$base; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
            }
        }
    }
    return $null
}

function Scan-Roccat {
    $path = "C:\Users\$username\AppData\Roaming\Roccat\Log"
    if (Test-Path $path) {
        $file = Get-LatestFile $path
        if ($file) {
            return @{ Driver="Roccat"; Path=$path; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
        }
    }
    return $null
}

function Scan-Razer {
    $path = "C:\ProgramData\Razer\Synapse3\Log"
    $logFile = Join-Path $path "SynapseService.log"
    if (Test-Path $logFile) {
        $modTime = (Get-Item $logFile).LastWriteTime
        $macroDetections = @()
        try {
            $lines = Get-Content $logFile -Encoding UTF8 -ErrorAction SilentlyContinue
            foreach ($line in $lines) {
                if ($line -match "Successfully executed macro-delete command") { $macroDetections += "Macro Deleted: $line" }
                elseif ($line -match "Successfully executed macro-set command")    { $macroDetections += "Macro Set: $line" }
                elseif ($line -match "Successfully executed deletebyfeature command") { $macroDetections += "Delete by Feature: $line" }
            }
        } catch {}
        $suspicious = (Is-RecentModification $modTime) -or ($macroDetections.Count -gt 0)
        return @{ Driver="Razer Synapse"; Path=$path; File="SynapseService.log"; LastModified=$modTime; Suspicious=$suspicious; MacroDetections=$macroDetections }
    }
    return $null
}

function Scan-LGHUB {
    $path = "C:\Users\$username\AppData\Local\LGHUB"
    $db = Join-Path $path "settings.db"
    if (Test-Path $db) {
        $modTime = (Get-Item $db).LastWriteTime
        return @{ Driver="Logitech G HUB"; Path=$path; File="settings.db"; LastModified=$modTime; Suspicious=(Is-RecentModification $modTime) }
    }
    return $null
}

function Scan-Lamzu {
    $paths = @(
        "C:\Users\$username\AppData\Local\LAMZU\LAMZU\LOG",
        "C:\Users\$username\AppData\Local\LAMZU\LOG"
    )
    foreach ($path in $paths) {
        if (Test-Path $path) {
            $file = Get-LatestFile $path
            if ($file) {
                return @{ Driver="Lamzu"; Path=$path; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
            }
        }
    }
    return $null
}

function Scan-Glorious {
    $path = "C:\Users\$username\AppData\Roaming\Glorious Core\logs"
    if (Test-Path $path) {
        $file = Get-LatestFile $path
        if ($file) {
            return @{ Driver="Glorious Core"; Path=$path; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
        }
    }
    return $null
}

function Scan-Corsair {
    $path = "C:\Users\$username\AppData\Roaming\CUE"
    if (Test-Path $path) {
        $files = @(Get-ChildItem $path -Filter "*.config" -ErrorAction SilentlyContinue) +
                 @(Get-ChildItem $path -Filter "*.cfg"    -ErrorAction SilentlyContinue)
        if ($files) {
            $file = $files | Sort-Object LastWriteTime -Descending | Select-Object -First 1
            return @{ Driver="Corsair iCUE"; Path=$path; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
        }
    }
    return $null
}

function Scan-CoolerMaster {
    $paths = @(
        "C:\ProgramData\CoolerMaster\MASTERPLUS",
        "C:\ProgramData\CoolerMaster\MASTERPLUS\Log"
    )
    foreach ($path in $paths) {
        if (Test-Path $path) {
            $files = @(Get-ChildItem $path -Filter "*.log" -ErrorAction SilentlyContinue) +
                     @(Get-ChildItem $path -ErrorAction SilentlyContinue)
            if ($files) {
                $file = $files | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                return @{ Driver="Cooler Master"; Path=$path; File=$file.Name; LastModified=$file.LastWriteTime; Suspicious=(Is-RecentModification $file.LastWriteTime) }
            }
        }
    }
    return $null
}

$scanners = @(
    { Scan-SteelSeries },
    { Scan-Roccat },
    { Scan-Razer },
    { Scan-LGHUB },
    { Scan-Lamzu },
    { Scan-Glorious },
    { Scan-Corsair },
    { Scan-CoolerMaster }
)

$results = @()
$suspiciousPaths = @()

Write-Host "`n=== Mouse Driver Scanner ===" -ForegroundColor Cyan
Write-Host "Scanning for mouse driver logs modified in the last 6 hours...`n" -ForegroundColor Gray

foreach ($scanner in $scanners) {
    $result = & $scanner
    if ($result) {
        $results += $result
        if ($result.Suspicious) {
            Write-Host "[!] $($result.Driver)" -ForegroundColor Red
            Write-Host "    Path:          $($result.Path)" -ForegroundColor Red
            Write-Host "    File:          $($result.File)" -ForegroundColor Red
            Write-Host "    Last Modified: $($result.LastModified)" -ForegroundColor Red
            if ($result.MacroDetections -and $result.MacroDetections.Count -gt 0) {
                Write-Host "    ⚠️  MACRO ACTIVITY: $($result.MacroDetections.Count) entries found" -ForegroundColor Yellow
            }
            $suspiciousPaths += $result.Path
        } else {
            Write-Host "[ ] $($result.Driver)" -ForegroundColor Green
            Write-Host "    Path:          $($result.Path)" -ForegroundColor DarkGray
            Write-Host "    File:          $($result.File)" -ForegroundColor DarkGray
            Write-Host "    Last Modified: $($result.LastModified)" -ForegroundColor DarkGray
        }
        Write-Host ""
    }
}

if ($results.Count -eq 0) {
    Write-Host "No mouse driver data found." -ForegroundColor Yellow
}

if ($suspiciousPaths.Count -gt 0) {
    Write-Host "`n⚠️  $($suspiciousPaths.Count) suspicious path(s) detected (modified in last 6h):" -ForegroundColor Red
    $suspiciousPaths | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    Write-Host ""
    $answer = Read-Host "Open suspicious folders in Explorer? (Y/N)"
    if ($answer -eq "Y" -or $answer -eq "y") {
        foreach ($p in $suspiciousPaths) {
            if (Test-Path $p) {
                Start-Process explorer.exe $p
            }
        }
        Write-Host "Folders opened." -ForegroundColor Green
    } else {
        Write-Host "Skipped." -ForegroundColor Gray
    }
} else {
    Write-Host "No suspicious activity detected." -ForegroundColor Green
}

Write-Host "`nScan complete. Press any key to exit..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
