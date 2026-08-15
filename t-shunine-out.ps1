@'
Write-Host "To saving history of Sun"
$F:SunSave = "F:\codie\shiny"
Write-Host "new-folder"
if (!(Test-Path -LiteralPath $SunSave)) {
    New-Item -ItemType Directory -Path $SunSave -Force | Out-Null
}
Write-Host "timetoTlB"
$Ts = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$F:FileName = Join-Path $SunSave "shyny-sun_$Ts.out"
$F:ErrorLog = Join-Path $SunSave "Error_$Ts.log"
$F:CmdLog   = Join-Path $SunSave "Command_$Ts.log"
$F:HistLog  = Join-Path $SunSave "History_$Ts.log"
Write-Host "UTF-8"
$ConvertTo = $false
Write-Host ""
Write-Host " Console History / Transcript"
Write-Host ""
Write-Host "[B] UTF-8 (BOM)"
Write-Host "[U] UTF-8 (No BOM)"
Write-Host "Enter = UTF-8 (BOM)"
Write-Host ""
do {
    $answer = (Read-Host "선택(B/U)").Trim().ToUpper()
    switch ($answer) {
        "" {
            $ConvertTo = $false
            $ok = $true
        }
        "B" {
            $ConvertTo = $false
            $ok = $true
        }
        "U" {
            $ConvertTo = $true
            $ok = $true
        }
        default {
            Write-Host "B, U 또는 Enter만 입력하세요."
            $ok = $false
        }
    }
} until ($ok)

Write-Host "UTF-8-ChangeFtn"
function Convert-ToUtf8NoBom {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    try {
        if (!(Test-Path -LiteralPath $Path)) {
            return
        }
        $text = [System.IO.File]::ReadAllText($Path)
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText(
            $Path,
            $text,
            $utf8NoBom
        )
    }
    catch {
        Write-Host ""
        Write-Host "UTF-8-convert-err: $($_.Exception.Message)"
    }
}
Write-Host "saving-ftn"
function Save-ErrorLog {
    param(
        [object]$ErrorRecord
    )
    try {
        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
        Add-Content -LiteralPath $ErrorLog `
            -Value "^=^" `
            -Encoding UTF8
        Add-Content -LiteralPath $ErrorLog `
            -Value "TIME : $Time" `
            -Encoding UTF8
        Add-Content -LiteralPath $ErrorLog `
            -Value "ERROR:" `
            -Encoding UTF8
        Add-Content -LiteralPath $ErrorLog `
            -Value ($ErrorRecord | Out-String) `
            -Encoding UTF8
    }
    catch {}
}
Write-Host "CMD-Ftn"
function Save-CommandLog {
    param(
        [string]$Command
    )
    try {
        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
        Add-Content -LiteralPath $CmdLog `
            -Value "[$Time] PS> $Command" `
            -Encoding UTF8
    }
    catch {}
}
Write-Host "INFO-str"
Write-Host ""
Write-Host " Power_Shell_Console_Logger"
Write-Host "Time      : $(Get-Date)"
Write-Host "Transcript : $FileName"
Write-Host "Error      : $ErrorLog"
Write-Host "Command    : $CmdLog"
Write-Host "History    : $HistLog"
Write-Host ""
Write-Host "Now-ReadLine-INFO"
try {
    $PSReadLineModule = Get-Module PSReadLine
    if ($PSReadLineModule) {
        Add-Content -LiteralPath $ErrorLog `
            -Value "PSReadLine Version : $($PSReadLineModule.Version)" `
            -Encoding UTF8
    }
}
catch {}

Write-Host "PSReadLine-loc-file"
try {
    $HistoryPath = (Get-PSReadLineOption).HistorySavePath
    Add-Content -LiteralPath $HistLog `
        -Value "HistorySavePath : $HistoryPath" `
        -Encoding UTF8
}
catch {
    $HistoryPath = $null
}
Write-Host "Transcript-Str"
$TranscriptStarted = $false
try {
    Start-Transcript -Path $FileName -Append -Force
    $TranscriptStarted = $true
}
catch {
    Write-Host "Transcript-err : $($_.Exception.Message)"
    Save-ErrorLog $_
}
Write-Host "...ing"
Write-Host ""
Write-Host " Power_Shell-Transcript-Started"
Write-Host " Time : $(Get-Date)"
Write-Host " TS   : $FileName"
Write-Host ""
Write-Host "loop"
try {
    while ($true) {
        try {
            $cmd = Read-Host "PS"
        }
        catch {
Write-Host "readline-err-self"
            Save-ErrorLog $_
            Write-Host ""
            Write-Host "err      :Read-Host"
            Write-Host $_.Exception.Message
            continue
        }
Write-Host "non-cmd"
        if ([string]::IsNullOrWhiteSpace($cmd)) {
            continue
        }
Write_Host "recording..." 
        Save-CommandLog $cmd
Write-Host "The-END"
        if ($cmd.Trim().ToLower() -eq "exit") {
            break
        }
Write-Host "run-typeing" 
        try {
            Invoke-Expression $cmd
        }
        catch {
            Save-ErrorLog $_
Write-Host ""
Write-Host "run-err-cmdline"
Write-Host $_.Exception.Message
        }
Write-Host "now_Auto_line_command"
        if ($Error.Count -gt 0) {
            $LastError = $Error[0]
            if ($LastError) {
                Save-ErrorLog $LastError
            }
        }
    }
}
catch {
Write-Host "ecpt        : Whole-loop" 
    Save-ErrorLog $_
Write-Host ""
Write-Host " err         : die"
Write-Host $_.Exception.Message
}
finally {
Write-Host "end     : cmdline" 
    if ($TranscriptStarted) {
        try {
            Stop-Transcript | Out-Null
        }
        catch {}
    }
Write-Host "copy    : readline" 
    try {
        if ($HistoryPath -and (Test-Path -LiteralPath $HistoryPath)) {
            Copy-Item `
                -LiteralPath $HistoryPath `
                -Destination $HistLog `
                -Force
        }
    }
    catch {
        Save-ErrorLog $_
    }
Write-Host "1" 
    if ($ConvertTo) {
        Convert-ToUtf8NoBom $FileName
        Convert-ToUtf8NoBom $ErrorLog
        Convert-ToUtf8NoBom $CmdLog
        Convert-ToUtf8NoBom $HistLog
Write-Host "1"
    }
    else {
Write-Host "complete-no-bom-file"
    }
Write-Host "fin.    : INFO^^"
Write-Host ""
Write-Host " suceed"
Write-Host "Transcript : $FileName"
Write-Host "Error      : $ErrorLog"
Write-Host "Command    : $CmdLog"
Write-Host "History    : $HistLog"
}
'@ | Set-Content "F:\codie\shiny\shiny.ps1" -Encoding Unicode
