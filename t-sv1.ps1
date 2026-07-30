# =====================================
# To saving history of Sun
Write-Host "Get-ChildItem I:\wsl\"
Write-Host "Start-Process cmd.exe -Verb RunAs"
Write-Host "powershell.exe -NoProfile -ExecutionPolicy Bypass -File "I:\wsl\t-sv1.ps1""
Write-Host "takeown /F "C:\Windows\ServiceState" /R /D Y"
Write-Host "icacls "C:\Windows\ServiceState" /grant Administrators:F /T"
Write-Host "Get-ChildItem C:\ -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notlike "C:\Windows\ServiceState*" }"
Write-Host "Get-Content "I:\wsl\t-t-sea.log" -Wait |"
Write-Host ">> Select-String "BLOCK" "
#=====================================

$SunSave = "I:\wsl\shiny"

# new folder
if (!(Test-Path $SunSave)) {
    New-Item -ItemType Directory -Path $SunSave -Force | Out-Null
}

# file name
$Now  = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$FileName = Join-Path $SunSave "Console_$Now.out"

# log
############################################################
# saving type
############################################################
[Console]::InputEncoding  = [System.Text.UTF8Encoding]::new()
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
$OutputEncoding = [System.Text.UTF8Encoding]::new()
chcp 65001 > $null
[Console]::Title = "NAVac Transcript Logger"

Write-Host ""
Write-Host "[B] (BOM)"
Write-Host "[U] (No BOM)"
Write-Host "Enter = (BOM)"
Write-Host ""
do
{
    $Select = (Read-Host " (B/U, Enter=B)").Trim().ToUpper()

    if ($Select -eq "")
    {
        $Select = "B"
    }

} until ($Select -eq "B" -or $Select -eq "U")

$ConvertTo = ($Select -eq "U")

Write-Host ""
Write-Host " : $Select"
Write-Host "=================================================="
Write-Host "=================================================="
# Transcript
Start-Transcript -Path $FileName -Append -Force

# ... rks ...
function Convert-To {
    param([string]$Path)

    $sun = [System.IO.File]::ReadAllText($Path)
    [System.IO.File]::WriteAllText(
        $Path,
        $sun,
        [System.Text.UTF8Encoding]::new($false)
    )
}

Write-Host "========================================"
Write-Host " PowerShell Transcript Started"
Write-Host " Time : $(Get-Date)"
Write-Host " History  : $FileName"
Write-Host "========================================"

# end this worktime 
$ExitKey = [System.ConsoleKey]::F12

Write-Host "this [$ExitKey] press on key"

while ($true)
{
    if ([Console]::KeyAvailable)
    {
        if ([Console]::ReadKey($true).Key -eq $ExitKey)
        {
            break
        }
    }

    Start-Sleep -Milliseconds 100
}
#Procesing cnting
$StartTime = Get-Date
try {
	while ($true)
	{
    	Start-Sleep -Seconds 1

    	if(Test-Path $FileName)
    	{
        	$File = Get-Item $FileName
        	$Elapsed = (Get-Date) - $StartTime

       	 # cnt line
        	$Lines = (Get-Content $FileName -ReadCount 8 |
                  	Measure-Object -Line).Lines

        	# rememory on line samely
        	Write-Host -NoNewline "`r"

        	Write-Host -NoNewline (
            	"[{0}]  Time:{1:hh\:mm\:ss}  Lines:{2:N0}  Size:{3:N2} MB" -f `
            	(Get-Date -Format "HH:mm:ss"),
            	$Elapsed,
            	$Lines,
            	($File.Length / 1MB)
        )
    }
}
}
finally {
# Transcript quit
    try{
	Stop-Transcript
        }
    catch {
        }

    if($ConvertTo){
       Convert-To $FileName
       Write-Host "complete : (No BOM)"
      } 
      else{
         Write-Host "complete : (BOM)"
    }

}