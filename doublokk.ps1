@'
$File = "I:\wsl\t-t-sea.log"
$Output = "I:\wsl-A\duplicate.csv"

# 시작 시간
$StartTime = Get-Date

# 전체 줄 수 확인
$Total = (Get-Content $File -Encoding Unicode).Count

Write-Host ""
Write-Host "======================================"
Write-Host "       중복값 검사 시작"
Write-Host "======================================"
Write-Host "전체 : $Total 개"
Write-Host ""

$Count = 0
$Data = @{}

Get-Content $File -Encoding Unicode | ForEach-Object {

    $Count++

    # 중복 검사
    if ($Data.ContainsKey($_)) {
        $Data[$_]++
    }
    else {
        $Data[$_] = 1
    }

    # 진행률 표시
    if (($Count % 10000) -eq 0 -or $Count -eq $Total) {

        $Percent = [math]::Round(($Count / $Total) * 1000, 4)

        $Elapsed = (Get-Date) - $StartTime
        $Time = $Elapsed.ToString("hh\:mm\:ss")

        Write-Host -NoNewline "`r처리 중... $Count / $Total [$Percent%] 경과시간: $Time"
    }
}

Write-Host "...ing..."

$Data.GetEnumerator() |
    Where-Object { $_.Value -gt 1 } |
    Sort-Object Value -Descending |
    ForEach-Object {
        "$($_.Key) [$($_.Value)]"
    } |
    Set-Content $Output -Encoding Unicode

$EndTime = Get-Date
$Elapsed = $EndTime - $StartTime

$DuplicateCount = ($Data.GetEnumerator() |
    Where-Object { $_.Value -gt 1 }).Count

Write-Host "======================================"
Write-Host "             완료"
Write-Host "======================================"
Write-Host "총 처리 : $Count 개"
Write-Host "중복값  : $DuplicateCount 개"
Write-Host "소요시간: $($Elapsed.ToString("hh\:mm\:ss"))"
Write-Host "결과파일: $Output"
Write-Host "======================================"
'@ | Set-Content "I:\wsl-A\doublokk.ps1" -Encoding Unicode
