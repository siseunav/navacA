#Write-Host "Get-Service Schedule"
#Write-Host "whoami /groups | findstr "S-1-5-32-544""
#윈도우 스케쥴 등록을 해보재이.
$IsAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $IsAdmin) {

    Start-Process powershell.exe `
        -Verb RunAs `
        -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""

    exit
}
Write-Host "cmd^ON"

$action = New-ScheduledTaskAction -Execute "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "F:\sun-glam.ps1"'

$trigger = New-ScheduledTaskTrigger -AtStartup

Register-ScheduledTask -TaskName "NAVac-PDS-IANU" -Action $action -Trigger $trigger -RunLevel Highest -Force

Write-Host "Scheduled Task -gotocheck"

#------------------------------------------------------------
#$action = New-ScheduledTaskAction `
#   -Execute "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe" `
#    -Argument '-NoProfile -ExecutionPolicy Bypass -File "F:\CODY\doublokk.ps1"'
#$trigger = New-ScheduledTaskTrigger -AtStartup
#
#$principal = New-ScheduledTaskPrincipal `
#    -UserId "SYSTEM" `
#    -LogonType ServiceAccount `
#    -RunLevel Highest
#
#Register-ScheduledTask `
#    -TaskName "NAV-PS-TERMINAL" `
#   -Action $action `
#    -Trigger $trigger `
#    -Principal $principal `
#    -Force