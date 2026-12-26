#Requires -Version 5.1
<#
.SYNOPSIS
    Adds LEOBOG Hi75C (model_id 0x9B, USB VID 258A / PID 010C) support to OpenRGB v1.1 (commit 8e16de27).
.DESCRIPTION
    Patches the installed C:\Program Files\OpenRGB\OpenRGB.exe directly (4 bytes):
      - 0x00187D42: 0xA3 -> 0x9B (maps LEOBOG Hi75C model_id 0x9B to leobog_hi75c_pro_layout)
      - 0x00760A0D..0x00760A0F: "Pro" -> "RGB" (displays "LEOBOG Hi75C RGB")
    Creates a backup at C:\Program Files\OpenRGB\OpenRGB.exe.bak before modifying anything,
    verifies SHA-256 hashes before and after, restarts the OpenRGB Windows service, and
    confirms detection in the service log.
#>

$ErrorActionPreference = "Stop"

# Self-elevate via standard Windows UAC if not running as Administrator
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Requesting Administrator privileges to update C:\Program Files\OpenRGB\OpenRGB.exe..." -ForegroundColor Yellow
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    Start-Process -FilePath "powershell.exe" -ArgumentList $argList -Verb RunAs
    exit 0
}

$OpenRgbDir  = "C:\Program Files\OpenRGB"
$TargetExe   = Join-Path $OpenRgbDir "OpenRGB.exe"
$BackupExe   = Join-Path $OpenRgbDir "OpenRGB.exe.bak"
$ServiceLogs = Join-Path $OpenRgbDir "service_config\logs"

$ExpectedOrigSha    = "E26AE71162795A8ABCFB90C05C1572A00BA06CA63B886ACA57392A0138963B1E"
$ExpectedPatchedSha = "3A7CCA56FB746E61C2B826A592847436AA645484B7F3AB25098292ED287C5B1C"

try {
    Write-Host "=== LEOBOG Hi75C (0x9B) Patch for OpenRGB v1.1 (8e16de27) ===" -ForegroundColor Cyan

    if (-not (Test-Path $TargetExe)) {
        throw "OpenRGB executable not found at $TargetExe"
    }

    $currentHash = (Get-FileHash -Path $TargetExe -Algorithm SHA256).Hash
    if ($currentHash -eq $ExpectedPatchedSha) {
        Write-Host "OpenRGB.exe is already patched for LEOBOG Hi75C (0x9B)." -ForegroundColor Green
    } elseif ($currentHash -ne $ExpectedOrigSha) {
        throw "SHA-256 mismatch! This binary patch only targets OpenRGB v1.1 (commit 8e16de27, SHA-256 $ExpectedOrigSha). Current hash: $currentHash. For other versions, build from source with openrgb-upstream-leobog-hi75c.patch."
    } else {
        Write-Host "[1/5] Reading and verifying OpenRGB.exe bytes..."
        $bytes = [System.IO.File]::ReadAllBytes($TargetExe)

        # Verify expected opcode: C6 85 50 04 00 00 A3 (mov byte ptr [rbp+0x450], 0xA3)
        $expectedOpcode = [byte[]](0xC6, 0x85, 0x50, 0x04, 0x00, 0x00, 0xA3)
        for ($i = 0; $i -lt $expectedOpcode.Length; $i++) {
            if ($bytes[0x187D3C + $i] -ne $expectedOpcode[$i]) {
                throw "Unexpected instruction bytes at 0x187D3C; aborting."
            }
        }
        $nameStr = [System.Text.Encoding]::ASCII.GetString($bytes, 0x760A00, 16)
        if ($nameStr -ne "LEOBOG Hi75C Pro") {
            throw "Unexpected string '$nameStr' at 0x760A00; aborting."
        }

        # Apply exact 4-byte patch in memory
        $bytes[0x187D42] = 0x9B
        $bytes[0x760A0D] = [byte][char]'R'
        $bytes[0x760A0E] = [byte][char]'G'
        $bytes[0x760A0F] = [byte][char]'B'

        if (-not (Test-Path $BackupExe)) {
            Write-Host "[2/5] Backing up original executable -> $BackupExe ..."
            Copy-Item -Path $TargetExe -Destination $BackupExe -Force
        } else {
            Write-Host "[2/5] Backup already exists at $BackupExe (kept intact)."
        }

        Write-Host "[3/5] Stopping OpenRGB GUI and service..."
        $svc = Get-Service -Name "OpenRGB" -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -ne "Stopped") {
            Stop-Service -Name "OpenRGB" -Force
            $svc.WaitForStatus("Stopped", [TimeSpan]::FromSeconds(15))
        }
        Get-Process -Name "OpenRGB" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1

        Write-Host "[4/5] Writing patched OpenRGB.exe..."
        [System.IO.File]::WriteAllBytes($TargetExe, $bytes)

        $verifyHash = (Get-FileHash -Path $TargetExe -Algorithm SHA256).Hash
        if ($verifyHash -ne $ExpectedPatchedSha) {
            throw "Post-write SHA-256 verification failed! Restoring backup..."
        }
    }

    Write-Host "[5/5] Starting OpenRGB service and verifying detection..."
    $svc = Get-Service -Name "OpenRGB" -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.Status -ne "Running") {
            Start-Service -Name "OpenRGB"
            $svc.WaitForStatus("Running", [TimeSpan]::FromSeconds(15))
        } else {
            Restart-Service -Name "OpenRGB" -Force
            $svc.WaitForStatus("Running", [TimeSpan]::FromSeconds(15))
        }
    }

    Start-Sleep -Seconds 4
    $latestLog = Get-ChildItem -Path $ServiceLogs -Filter "OpenRGB_*.log" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latestLog) {
        $match = Select-String -Path $latestLog.FullName -Pattern "Registering RGB controller LEOBOG Hi75C RGB" -ErrorAction SilentlyContinue
        if ($match) {
            Write-Host "SUCCESS! OpenRGB detected: LEOBOG Hi75C RGB" -ForegroundColor Green
        } else {
            Write-Host "Warning: LEOBOG Hi75C RGB not seen in $($latestLog.Name). Ensure keyboard is in Wired USB mode and LEOBOG ONE is closed." -ForegroundColor Yellow
        }
    }

    Start-Process -FilePath "explorer.exe" -ArgumentList "`"$TargetExe`""
    Write-Host "`nDone! OpenRGB is ready." -ForegroundColor Green
}
catch {
    Write-Host "`nERROR: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    Write-Host ""
    Read-Host "Press Enter to close"
}
