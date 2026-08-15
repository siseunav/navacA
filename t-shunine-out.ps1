@'
# =====================================
# To saving history of Sun
# =====================================

Write-Host "To saving history of Sun"

# -------------------------------------
# 저장 폴더
# -------------------------------------
$SaveDir = "F:\codie\shiny"

Write-Host "new-folder"

if (!(Test-Path -LiteralPath $SaveDir)) {
    New-Item -ItemType Directory -Path $SaveDir -Force | Out-Null
}

Write-Host "timetoTlB"

# -------------------------------------
# 시간 / 파일명
# -------------------------------------
$Ts = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"

$TranscriptFile = Join-Path $SaveDir "shiny-sun_$Ts.out"
$ErrorLog       = Join-Path $SaveDir "Error_$Ts.log"
$CmdLog         = Join-Path $SaveDir "Command_$Ts.log"
$HistLog        = Join-Path $SaveDir "History_$Ts.log"

Write-Host "UTF-8"

# -------------------------------------
# UTF-8 선택
# -------------------------------------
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


# =====================================
# UTF-8 No BOM 변환
# =====================================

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


# =====================================
# Error Log
# =====================================

Write-Host "saving-ftn"

function Save-ErrorLog {

    param(
        [object]$ErrorRecord
    )

    try {

        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"

        Add-Content `
            -LiteralPath $ErrorLog `
            -Value "==================================================" `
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


# =====================================
# Command Log
# =====================================

Write-Host "CMD-Ftn"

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


# =====================================
# INFO
# =====================================

Write-Host "INFO-str"

Write-Host ""
Write-Host " Power_Shell_Console_Logger"
Write-Host "Time       : $(Get-Date)"
Write-Host "Transcript : $TranscriptFile"
Write-Host "Error      : $ErrorLog"
Write-Host "Command    : $CmdLog"
Write-Host "History    : $HistLog"
Write-Host ""


# =====================================
# PSReadLine INFO
# =====================================

Write-Host "Now-ReadLine-INFO"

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


# =====================================
# PSReadLine History 위치
# =====================================

Write-Host "PSReadLine-loc-file"

try {

    $HistoryPath = (Get-PSReadLineOption).HistorySavePath

    Add-Content `
        -LiteralPath $HistLog `
        -Value "HistorySavePath : $HistoryPath" `
        -Encoding Unicode
}

catch {

    $HistoryPath = $null
}


# =====================================
# Transcript 시작
# =====================================

Write-Host "Transcript-Str"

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


# =====================================
# 시작 메시지
# =====================================

Write-Host "...ing"

Write-Host ""
Write-Host " Power_Shell-Transcript-Started"
Write-Host " Time : $(Get-Date)"
Write-Host " TS   : $TranscriptFile"
Write-Host ""


# =====================================
# COMMAND LOOP
# =====================================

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
            Write-Host "err : Read-Host"
            Write-Host $_.Exception.Message

            continue
        }


        # -----------------------------
        # 빈 명령
        # -----------------------------

        Write-Host "non-cmd"

        if ([string]::IsNullOrWhiteSpace($cmd)) {
            continue
        }


        # -----------------------------
        # 명령 기록
        # -----------------------------

        Write-Host "recording..."

        Save-CmdLog $cmd


        # -----------------------------
        # exit
        # -----------------------------

        Write-Host "The-END"

        if ($cmd.Trim().ToLower() -eq "exit") {
            break
        }


        # -----------------------------
        # 명령 실행
        # -----------------------------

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


        # -----------------------------
        # Error 자동 기록
        # -----------------------------

        Write-Host "now_Auto_line_command"

        if ($Error.Count -gt 0) {

            $LastError = $Error[0]

            if ($LastError) {
                Save-ErrorLog $LastError
            }
        }
    }
}


# =====================================
# 전체 오류
# =====================================

catch {

    Write-Host "ecpt : Whole-loop"

    Save-ErrorLog $_

    Write-Host ""
    Write-Host "err : die"
    Write-Host $_.Exception.Message
}


# =====================================
# 종료
# =====================================

finally {

    Write-Host "end : cmdline"


    # ---------------------------------
    # Transcript 종료
    # ---------------------------------

    if ($TranscriptStarted) {

        try {
            Stop-Transcript | Out-Null
        }

        catch {}
    }


    # ---------------------------------
    # PSReadLine History 복사
    # ---------------------------------

    Write-Host "copy : readline"

    try {

        if ($HistoryPath -and
            (Test-Path -LiteralPath $HistoryPath)) {

            Copy-Item `
                -LiteralPath $HistoryPath `
                -Destination $HistLog `
                -Force
        }
    }

    catch {

        Save-ErrorLog $_
    }


    # ---------------------------------
    # UTF-8 변환
    # ---------------------------------

    Write-Host "1"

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


    # ---------------------------------
    # 최종 정보
    # ---------------------------------

    Write-Host "fin. : INFO^^"

    Write-Host ""
    Write-Host "succeed"

    Write-Host "Transcript : $TranscriptFile"
    Write-Host "Error      : $ErrorLog"
    Write-Host "Command    : $CmdLog"
    Write-Host "History    : $HistLog"
}
'@ | Set-Content "F:\codie\shiny\shiny.ps1" -Encoding Unicode
