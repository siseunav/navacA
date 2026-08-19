# =====================================
# PowerShell Console Logger
# for useful 
# =====================================#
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
# =====================================#
# 기본 경로
# =====================================#
$SaveDir = "F:\codie\shiny"
$SOURCE  = "F:\codie\shiny"
$LOGDIR  = "I:\wsl\shiny"
if (!(Test-Path -LiteralPath $SaveDir)) {
    New-Item -ItemType Directory -Path $SaveDir -Force |
        Out-Null
}
if (!(Test-Path -LiteralPath $LOGDIR)) {
    New-Item -ItemType Directory -Path $LOGDIR -Force |
        Out-Null
}
Write-Host "new-folder"
# =====================================#
# 현재 세션 로그 파일
# =====================================#
$Ts = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$TranscriptFile = Join-Path $SaveDir "shiny-sun_$Ts.out"
$ErrorLog       = Join-Path $SaveDir "Error_$Ts.log"
$CmdLog         = Join-Path $SaveDir "Command_$Ts.log"
$HistLog        = Join-Path $SaveDir "History_$Ts.log"
Write-Host "OUT"
# =====================================#
# 파일 종류 배열
# =====================================#
$LOG_TYPES = @(
    @{
        Name   = "Command"
        Filter = "Command_*.log"
        Output = Join-Path $LOGDIR "Command.log"
    }
    @{
        Name   = "Error"
        Filter = "Error_*.log"
        Output = Join-Path $LOGDIR "Error.log"
    }
    @{
        Name   = "History"
        Filter = "History_*.log"
        Output = Join-Path $LOGDIR "History.log"
    }
    @{
        Name   = "ShinySun"
        Filter = "shiny-sun_*.out"
        Output = Join-Path $LOGDIR "shiny-sun.log"
    }
)
# =====================================
# 파일별 마지막 읽은 위치
# =====================================#
$POSITION = @{}
# =====================================#
# UTF-8 변환
# =====================================#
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
# =====================================#
# UTF-8 No BOM
# =====================================#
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
        $utf8NoBom =
            New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText(
            $Path,
            $text,
            $utf8NoBom
        )
    }
    catch {
        Write-Host ""
        Write-Host "UTF-8-convert-err : $($_.Exception.Message)"
    }
}
# =====================================#
# Error Log
# =====================================#
function Save-ErrorLog {
    param(
        [object]$ErrorRecord
    )
    try {
        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
        Add-Content `
            -LiteralPath $ErrorLog `
            -Value "^=^" `
            -Encoding UTF8
        Add-Content `
            -LiteralPath $ErrorLog `
            -Value "TIME : $Time" `
            -Encoding UTF8
        Add-Content `
            -LiteralPath $ErrorLog `
            -Value "ERROR:" `
            -Encoding UTF8
        Add-Content `
            -LiteralPath $ErrorLog `
            -Value ($ErrorRecord | Out-String) `
            -Encoding UTF8
    }
    catch {}
}
# =====================================#
# Command Log
# =====================================#
function Save-CmdLog {
    param(
        [string]$Cmd
    )
    try {
        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
        Add-Content `
            -LiteralPath $CmdLog `
            -Value "[$Time] PS> $Cmd" `
            -Encoding Unicode
    }
    catch {}
}
# =====================================#
# 기본 정보
# =====================================#
Write-Host ""
Write-Host " Power_Shell_Console_Logger"
Write-Host "Time       : $(Get-Date)"
Write-Host "Transcript : $TranscriptFile"
Write-Host "Error      : $ErrorLog"
Write-Host "Command    : $CmdLog"
Write-Host "History    : $HistLog"
Write-Host ""
# =====================================#
# PSReadLine
# =====================================#
try {
    $PSReadLineModule = Get-Module PSReadLine
    if ($PSReadLineModule) {
        Add-Content `
            -LiteralPath $ErrorLog `
            -Value "PSReadLine Version : $($PSReadLineModule.Version)" `
            -Encoding UTF8
    }
}
catch {}
# =====================================#
# History Path
# =====================================#
$HistoryPath = $null
try {
    $HistoryPath =
        (Get-PSReadLineOption).HistorySavePath
    Add-Content `
        -LiteralPath $HistLog `
        -Value "HistorySavePath : $HistoryPath" `
        -Encoding Unicode
}
catch {
    $HistoryPath = $null
}
# =====================================#
# Transcript
# =====================================#
$TranscriptStarted = $false
try {
    Start-Transcript `
        -Path $TranscriptFile `
        -Append `
        -Force
    $TranscriptStarted = $true
}
catch {
    Write-Host "Transcript-err : $($_.Exception.Message)"
    Save-ErrorLog $_
}
Write-Host "Power_Shell-Transcript-Started"
Write-Host "Time : $(Get-Date)"
Write-Host "TS   : $TranscriptFile"
Write-Host ""
# =====================================#
# 파일 감시 함수
# =====================================#
function Update-MergedLogs {
    foreach ($TYPE in $LOG_TYPES) {
        $FILES = Get-ChildItem `
            -Path $SOURCE `
            -Filter $TYPE.Filter `
            -File `
            -ErrorAction SilentlyContinue
        foreach ($FILE in $FILES) {
            $KEY = $FILE.FullName
            if (-not $POSITION.ContainsKey($KEY)) {
                $POSITION[$KEY] = 0
            }
            $LENGTH = $FILE.Length
            # ---------------------------------#
            # 파일 내용 증가
            # ---------------------------------#
            if ($LENGTH -gt $POSITION[$KEY]) {
                try {
                    $TEXT = Get-Content `
                        -LiteralPath $FILE.FullName `
                        -Raw `
                        -ErrorAction Stop
                    if ($TEXT) {
                        $TIME =
                            Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
                        Add-Content `
                            -LiteralPath $TYPE.Output `
                            -Value @"
#==================================================#
[$($TYPE.Name)]
FILE : $($FILE.Name)
TIME : $TIME
#==================================================#
$TEXT
"@
                    }
                    $POSITION[$KEY] = $LENGTH
                }
                catch {
                    Write-Host `
                        "MERGE ERROR : $($FILE.Name)"
                    Save-ErrorLog $_
                }
            }
            # ---------------------------------#
            # getting smaller file-size  #
            # ---------------------------------#
            elseif ($LENGTH -lt $POSITION[$KEY]) {
                Write-Host `
                    "FILE RESET : $($FILE.Name)"

                $POSITION[$KEY] = 0
            }
        }
    }
}
Write-Host "loop"
try {
    while ($true) {
        # ---------------------------------#
        # 새 로그 파일 / 변경된 로그 확인#
        # ---------------------------------#

        Update-MergedLogs

        # ---------------------------------#
        # 명령 입력#
        # ---------------------------------#
        try {
            $cmd = Read-Host "PS"
        }
        catch {
            Write-Host "readline-err-self"
            Save-ErrorLog $_
            Write-Host ""
            Write-Host "err : Read-Host"
            Write-Host $_.Exception.Message
            continue
        }
        if ([string]::IsNullOrWhiteSpace($cmd)) {
            continue
        }
        Save-CmdLog $cmd
        if ($cmd.Trim().ToLower() -eq "exit") {
            break
        }
Write-Host ""
        try {
            Invoke-Expression $cmd
        }
        catch {
            Save-ErrorLog $_
            Write-Host ""
            Write-Host "run-err-cmdline"
            Write-Host $_.Exception.Message
        }
Write-Host "saving err"
        if ($Error.Count -gt 0) {
            $LastError = $Error[0]
            if ($LastError) {
                Save-ErrorLog $LastError
            }
        }
    }
}
catch {
    Write-Host "ecpt : Whole-loop"
    Save-ErrorLog $_
    Write-Host ""
    Write-Host "err : die"
    Write-Host $_.Exception.Message
}
finally {
    Write-Host "end : cmdline"
Write-Host ""
    if ($TranscriptStarted) {
        try {
            Stop-Transcript | Out-Null
        }
        catch {}
    }
Write-Host "co-pie : readline"
    try {
        if (
            $HistoryPath -and
            (Test-Path -LiteralPath $HistoryPath)
        ) {
            Copy-Item `
                -LiteralPath $HistoryPath `
                -Destination $HistLog `
                -Force
        }
    }
    catch {
        Save-ErrorLog $_
    }

Write-Host ""
    if ($ConvertTo) {
        Convert-ToUtf8NoBom $TranscriptFile
        Convert-ToUtf8NoBom $ErrorLog
        Convert-ToUtf8NoBom $CmdLog
        Convert-ToUtf8NoBom $HistLog
        Write-Host "변환 완료 : UTF-8 (No BOM)"
    }

    else {
        Write-Host "저장 완료 : UTF-8 (BOM)"
    }
	Write-Host "fin. : INFO^^"
	Write-Host ""
	Write-Host "succeed"
	Write-Host "Transcript : $TranscriptFile"
	Write-Host "Error      : $ErrorLog"
	Write-Host "Command    : $CmdLog"
	Write-Host "History    : $HistLog"
}