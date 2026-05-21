$Apps = Get-ItemProperty `
HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, `
HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* `
-ErrorAction SilentlyContinue |
Where-Object {
    $_.DisplayName -like "*McAfee*" -and
    $_.DisplayName -notlike "*WebAdvisor*"
}

if ($Apps) {
    Write-Host "McAfee still detected"
    exit 1
}

Write-Host "McAfee removed"
exit 0