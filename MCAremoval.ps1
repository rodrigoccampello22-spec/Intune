# =========================================================
# McAfee Removal Script (Intune Platform Safe)
# Based on Andrew Taylor approach, hardened for Intune
# =========================================================

$ErrorActionPreference = "Continue"

$BasePath = "C:\ProgramData\Debloat"
$LogFile  = "$BasePath\McAfeeRemoval.log"

$ZipUrl = "https://github.com/andrew-s-taylor/public/raw/main/De-Bloat/mcafeeclean.zip"
$ZipFile = "$BasePath\mcafee.zip"
$ExtractPath = "$BasePath\mcnew"

if (!(Test-Path $BasePath)) {
    New-Item -Path $BasePath -ItemType Directory -Force | Out-Null
}

function Log {
    param([string]$Message)
    $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$Time :: $Message" | Out-File -FilePath $LogFile -Append -Encoding utf8
}

Log "===== McAfee Removal Started ====="

# ---------------------------------------------------------
# DOWNLOAD TOOL
# ---------------------------------------------------------
try {
    Log "Downloading McAfee cleanup package..."

    Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing

    if (!(Test-Path $ZipFile) -or ((Get-Item $ZipFile).Length -lt 1MB)) {
        throw "Download failed or file too small"
    }

    Log "Download successful"
}
catch {
    Log "ERROR downloading package: $_"
    exit 1
}

# ---------------------------------------------------------
# EXTRACT TOOL
# ---------------------------------------------------------
try {
    Log "Extracting package..."

    if (!(Test-Path $ExtractPath)) {
        New-Item -Path $ExtractPath -ItemType Directory -Force | Out-Null
    }

    Expand-Archive -Path $ZipFile -DestinationPath $ExtractPath -Force

    $CleanupTool = Join-Path $ExtractPath "Mccleanup.exe"

    if (!(Test-Path $CleanupTool)) {
        throw "Mccleanup.exe not found after extraction"
    }

    Log "Extraction successful"
}
catch {
    Log "ERROR extracting package: $_"
    exit 1
}

# ---------------------------------------------------------
# RUN MCAFEE CLEANUP TOOL (CRITICAL SECTION)
# ---------------------------------------------------------
try {
    Log "Running McAfee cleanup tool..."

    $Args = "-p StopServices,MFSY,PEF,MXD,CSP,Sustainability,MOCP,MFP,APPSTATS,Auth,EMproxy,FWdiver,HW,MAS,MAT,MBK,MCPR,McProxy,McSvcHost,VUL,MHN,MNA,MOBK,MPFP,MPFPCU,MPS,SHRED,MPSCU,MQC,MQCCU,MSAD,MSHR,MSK,MSKCU,MWL,NMC,RedirSvc,VS,REMEDIATION,MSC,YAP,TRUEKEY,LAM,PCB,Symlink,SafeConnect,MGS,WMIRemover,RESIDUEFWDRIVER,Redir,MSHR,WPS,MSSPlus -v -s"

    $proc = Start-Process -FilePath $CleanupTool -ArgumentList $Args -PassThru -WindowStyle Hidden
    $proc.WaitForExit()

    Log "Cleanup tool exited with code: $($proc.ExitCode)"

    # Give McAfee services time to fully stop
    Start-Sleep -Seconds 15
}
catch {
    Log "ERROR running cleanup tool: $_"
}

# ---------------------------------------------------------
# MSI / LEGACY MCAFEE REMOVAL
# ---------------------------------------------------------
try {
    Log "Searching for installed McAfee products..."

    $Apps = Get-ItemProperty `
        HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, `
        HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* `
        -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like "*McAfee*" -and $_.DisplayName -notlike "*WebAdvisor*" }

    foreach ($App in $Apps) {

        Log "Uninstalling: $($App.DisplayName)"

        if ($App.QuietUninstallString) {
            $proc = Start-Process "cmd.exe" -ArgumentList "/c $($App.QuietUninstallString)" -PassThru -WindowStyle Hidden
            $proc.WaitForExit()
        }
        elseif ($App.UninstallString -match "msiexec") {
            $proc = Start-Process "msiexec.exe" -ArgumentList "/X $($App.PSChildName) /qn /norestart" -PassThru -WindowStyle Hidden
            $proc.WaitForExit()
        }
        elseif ($App.UninstallString) {
            $proc = Start-Process "cmd.exe" -ArgumentList "/c $($App.UninstallString) /quiet /norestart" -PassThru -WindowStyle Hidden
            $proc.WaitForExit()
        }
    }

    Log "MSI uninstall phase completed"
}
catch {
    Log "ERROR during MSI uninstall: $_"
}

# ---------------------------------------------------------
# FINAL CLEANUP
# ---------------------------------------------------------
try {
    Log "Cleaning leftover folders..."

    Remove-Item "C:\Program Files\McAfee" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "C:\Program Files (x86)\McAfee" -Recurse -Force -ErrorAction SilentlyContinue

    Log "Folder cleanup complete"
}
catch {
    Log "Cleanup warning: $_"
}

# ---------------------------------------------------------
# STABILIZATION (IMPORTANT FOR INTUNE)
# ---------------------------------------------------------
Log "Final stabilization delay"
Start-Sleep -Seconds 20

Log "===== McAfee Removal Completed ====="
exit 0