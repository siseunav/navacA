# =====================================
# To saving history of Sun
# =====================================

# 로그 저장 폴더
$SunSave = "I:\wsl\shiny"

# 폴더 없으면 생성
if (!(Test-Path $SunSave)) {
    New-Item -ItemType Directory -Path $SunSave -Force | Out-Null
}

# 파일명
$Ts  = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$FileName = Join-Path $SunSave "Console_$Ts.out"

# 로그 시작
############################################################
# 저장 방식 선택
$ConvertTo = $false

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
############################################################

Write-Host "=================================================="
# Transcript 시작
Start-Transcript -Path $FileName -Append -Force

# ... 작업 ...
function Convert-To {
    param([string]$Path)

    $text = [System.IO.File]::ReadAllText($Path)
    [System.IO.File]::WriteAllText(
        $Path,
        $TShistory,
        [System.Text.UTF8Encoding]::new($false)
    )
}

Write-Host "========================================"
Write-Host " PowerShell Transcript Started"
Write-Host " Time : $(Get-Date)"
Write-Host " TS  : $FileName"
Write-Host "========================================"

# Ctrl+C를 누를 때까지 대기
try {
    while ($true) {
        $cmd = Read-Host "PS"

        if ($cmd -eq "exit") {
            break
        }

        Invoke-Expression $cmd
    }
}
finally {
    try {
        Stop-Transcript
    } catch {}

    if ($ConvertTo) {
        Convert-To $FileName
    }
}
finally {
# Transcript 종료
    try {
    Stop-Transcript
    } catch {}

    if($ConvertTo)
    {
        Convert-To $FileName
        Write-Host "변환 완료 : (No BOM)"
    }
    else
    {
        Write-Host "저장 완료 : (BOM)"
    }

}