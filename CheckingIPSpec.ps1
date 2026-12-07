
# ============================================================
# POWERSHELL 5.1
# UNICODE DUPLICATE + MATHEMATICAL ANALYZER
#
# INPUT:
# I:\wsl\t-t-sea.log
#
# OUTPUT:
# I:\wsl-A\duplicate.csv
# I:\wsl-A\duplicate_math_report.txt
#
# ENCODING:
# UTF-16 LE
#
# FEATURES:
# 1. DUPLICATE ANALYSIS
# 2. JAVA STRING HASHCODE
# 3. JAVA DOUBLE HASHCODE
# 4. UTF-8 / UTF-16 BYTE COUNT
# 5. EQUILATERAL TRIANGLE
# 6. INCIRCLE / CIRCUMCIRCLE
# 7. PERFECT NUMBER
# 8. EINSTEIN E=MC^2
# 9. EULER IDENTITY
# 10. HANGUL UNICODE MAPPING
# ============================================================

$ErrorActionPreference = "Stop"

# ------------------------------------------------------------
# 1. PATHS
# ------------------------------------------------------------

$File = "I:\wsl\t-t-sea.log"
$Output = "I:\wsl-A\duplicate.csv"
$ReportPath = "I:\wsl-A\duplicate_math_report.txt"

# ------------------------------------------------------------
# 2. ENCODING
# ------------------------------------------------------------

$UNICODE = [System.Text.Encoding]::Unicode
$UTF8 = New-Object System.Text.UTF8Encoding($false)

# 콘솔 핸들 오류 방지를 위해 Console.OutputEncoding은 변경하지 않음
$OutputEncoding = $UTF8

# ------------------------------------------------------------
# 3. BASIC VALIDATION
# ------------------------------------------------------------

if (-not (Test-Path -LiteralPath "I:\")) {
    throw "DRIVE I: IS NOT READY."
}

if (-not [System.IO.File]::Exists($File)) {
    throw "INPUT FILE NOT FOUND: $File"
}

$OutputDirectory = [System.IO.Path]::GetDirectoryName($Output)

if (-not [System.IO.Directory]::Exists($OutputDirectory)) {
    [System.IO.Directory]::CreateDirectory($OutputDirectory) | Out-Null
}

# ------------------------------------------------------------
# 4. JAVA STRING HASHCODE
#
# hash = 31 * hash + character
# 32-bit signed integer
# ------------------------------------------------------------

function Get-JavaStringHash {

    param(
        [AllowEmptyString()]
        [string]$Text
    )

    [long]$Hash = 0
    [long]$Modulus = 4294967296

    for ([int]$i = 0; $i -lt $Text.Length; $i++) {

        $Character = [int][char]$Text[$i]

        $Hash = (($Hash * 31) + $Character) % $Modulus
    }

    if ($Hash -ge 2147483648) {
        $Hash -= 4294967296
    }

    return [int]$Hash
}

# ------------------------------------------------------------
# 5. JAVA DOUBLE HASHCODE
#
# Double.hashCode()
# high 32 bits XOR low 32 bits
# ------------------------------------------------------------

function Get-JavaDoubleHash {

    param(
        [double]$Value
    )

    [long]$Bits = [System.BitConverter]::DoubleToInt64Bits($Value)

    [long]$High = $Bits -shr 32
    [long]$Low = $Bits -band 4294967295

    [long]$Hash = $High -bxor $Low

    $Hash = $Hash -band 4294967295

    if ($Hash -ge 2147483648) {
        $Hash -= 4294967296
    }

    return [int]$Hash
}

# ------------------------------------------------------------
# 6. BYTE COUNT
# ------------------------------------------------------------

function Get-TextByteInformation {

    param(
        [AllowEmptyString()]
        [string]$Text
    )

    $UTF8Bytes = [System.Text.Encoding]::UTF8.GetByteCount($Text)

    $UTF16Bytes = [System.Text.Encoding]::Unicode.GetByteCount($Text)

    return [PSCustomObject]@{
        Characters = $Text.Length
        UTF8Bytes  = $UTF8Bytes
        UTF16Bytes = $UTF16Bytes
    }
}

# ------------------------------------------------------------
# 7. COUNT TOTAL LINES
# ------------------------------------------------------------

Write-Host ""
Write-Host "=============================================="
Write-Host "       UNICODE DUPLICATE ANALYZER"
Write-Host "=============================================="

$StartTime = Get-Date

$Reader = New-Object System.IO.StreamReader(
    $File,
    $UNICODE,
    $true
)

[long]$Total = 0

try {

    while ($null -ne $Reader.ReadLine()) {
        $Total++
    }

}
finally {

    $Reader.Close()
}

if ($Total -le 0) {
    throw "INPUT FILE IS EMPTY."
}

Write-Host "INPUT FILE : $File"
Write-Host "TOTAL LINES: $Total"
Write-Host ""

# ------------------------------------------------------------
# 8. DUPLICATE ANALYSIS
# ------------------------------------------------------------

$Data = New-Object 'System.Collections.Generic.Dictionary[string,long]' (
    [System.StringComparer]::Ordinal
)

$Reader = New-Object System.IO.StreamReader(
    $File,
    $UNICODE,
    $true
)

[long]$Count = 0

try {

    while ($null -ne ($Line = $Reader.ReadLine())) {

        $Count++

        if ($Data.ContainsKey($Line)) {

            $Data[$Line]++

        }
        else {

            $Data.Add($Line, 1)

        }

        if (($Count % 10000) -eq 0 -or $Count -eq $Total) {

            $Percent = [Math]::Round(
                ($Count / [double]$Total) * 100,
                2
            )

            $Elapsed = (Get-Date) - $StartTime

            $Time = $Elapsed.ToString("hh\:mm\:ss")

            Write-Progress `
                -Activity "Duplicate Analysis" `
                -Status "$Count / $Total | $Percent% | $Time" `
                -PercentComplete $Percent
        }
    }

}
finally {

    $Reader.Close()

    Write-Progress -Activity "Duplicate Analysis" -Completed
}

# ------------------------------------------------------------
# 9. CREATE DUPLICATE OBJECTS
# ------------------------------------------------------------

$DuplicateRows = @(
    $Data.GetEnumerator() |
    Where-Object {
        $_.Value -gt 1
    } |
    ForEach-Object {

        $Text = [string]$_.Key

        $ByteInfo = Get-TextByteInformation -Text $Text

        $JavaHash = Get-JavaStringHash -Text $Text

        [PSCustomObject]@{
            Text        = $Text
            Count       = [long]$_.Value
            JavaHash    = $JavaHash
            Characters  = $ByteInfo.Characters
            UTF8Bytes   = $ByteInfo.UTF8Bytes
            UTF16Bytes  = $ByteInfo.UTF16Bytes
        }

    } |
    Sort-Object -Property @{
        Expression = "Count"
        Descending = $true
    }, Text
)

# ------------------------------------------------------------
# 10. SAVE DUPLICATE CSV
# ------------------------------------------------------------

$CSVLines = @(
    $DuplicateRows |
    ConvertTo-Csv -NoTypeInformation
)

[System.IO.File]::WriteAllLines(
    $Output,
    [string[]]$CSVLines,
    $UNICODE
)

$DuplicateCount = $DuplicateRows.Count

$UniqueCount = $Data.Count

# ------------------------------------------------------------
# 11. MATHEMATICAL CONSTANTS
# ------------------------------------------------------------

$Invariant = [System.Globalization.CultureInfo]::InvariantCulture

$Pi = [Math]::PI
$Sqrt3 = [Math]::Sqrt(3.0)

# ------------------------------------------------------------
# 12. EQUILATERAL TRIANGLE
#
# S = SQRT(3) / 4 * a^2
#
# a^2 = 4S / SQRT(3)
# ------------------------------------------------------------

[double]$TriangleArea = 2821824.0

[double]$SideSquared = (4.0 * $TriangleArea) / $Sqrt3

[double]$Side = [Math]::Sqrt($SideSquared)

# ------------------------------------------------------------
# 13. INCIRCLE
#
# r^2 = a^2 / 12
# Area = PI * r^2
# ------------------------------------------------------------

[double]$InnerRadius = $Side / (2.0 * $Sqrt3)

[double]$InnerRadiusSquared = $SideSquared / 12.0

[double]$InnerArea = $Pi * $InnerRadiusSquared

[long]$InnerInteger = [long][Math]::Floor($InnerArea)

$InnerString = $InnerArea.ToString("R", $Invariant)

$InnerHash = Get-JavaDoubleHash -Value $InnerArea

$InnerStringHash = Get-JavaStringHash -Text $InnerString

$InnerBytes = Get-TextByteInformation -Text $InnerString

# ------------------------------------------------------------
# 14. CIRCUMCIRCLE
#
# R^2 = a^2 / 3
# Area = PI * R^2
# ------------------------------------------------------------

[double]$OuterRadius = $Side / $Sqrt3

[double]$OuterRadiusSquared = $SideSquared / 3.0

[double]$OuterArea = $Pi * $OuterRadiusSquared

[long]$OuterInteger = [long][Math]::Floor($OuterArea)

$OuterString = $OuterArea.ToString("R", $Invariant)

$OuterHash = Get-JavaDoubleHash -Value $OuterArea

$OuterStringHash = Get-JavaStringHash -Text $OuterString

$OuterBytes = Get-TextByteInformation -Text $OuterString

# ------------------------------------------------------------
# 15. INTEGER AND STRING INFORMATION
# ------------------------------------------------------------

$OuterIntegerString = $OuterInteger.ToString($Invariant)

$OuterIntegerHash = Get-JavaStringHash -Text $OuterIntegerString

$OuterIntegerBytes = Get-TextByteInformation -Text $OuterIntegerString

# ------------------------------------------------------------
# 16. PERFECT NUMBERS
#
# N = 2^(p-1) * (2^p - 1)
# ------------------------------------------------------------

$PerfectExponents = @(2, 3, 5, 7, 13)

$PerfectResults = New-Object 'System.Collections.Generic.List[object]'

foreach ($P in $PerfectExponents) {

    [long]$PerfectNumber = ([Math]::Pow(2, $P - 1)) * (
        [Math]::Pow(2, $P) - 1
    )

    [double]$Energy = [double]$PerfectNumber * (
        299792458.0 * 299792458.0
    )

    $PerfectResults.Add(
        [PSCustomObject]@{
            P      = $P
            Number = $PerfectNumber
            Energy = $Energy
        }
    )
}

# ------------------------------------------------------------
# 17. EINSTEIN CONSTANT
#
# E = mc^2
# ------------------------------------------------------------

[double]$LightSpeed = 299792458.0

[double]$LightSpeedSquared = $LightSpeed * $LightSpeed

[long]$Mass81044 = 81044

[double]$Energy81044 = $Mass81044 * $LightSpeedSquared

# ------------------------------------------------------------
# 18. EULER IDENTITY
#
# e^(i*pi) + 1 = 0
# -N * e^(i*pi) = N
# ------------------------------------------------------------

[double]$EulerCos = [Math]::Cos($Pi)

[long]$EulerResult = [Math]::Round(
    -$Mass81044 * $EulerCos
)

# ------------------------------------------------------------
# 19. SQUARE ROOT
# ------------------------------------------------------------

[double]$Sqrt81044 = [Math]::Sqrt(81044.0)

[int]$SqrtFloor = [Math]::Floor($Sqrt81044)

# ------------------------------------------------------------
# 20. HANGUL UNICODE MAPPING
#
# Hangul syllables:
# U+AC00 ~ U+D7A3
# 44032 ~ 55203
# Total 11172
# ------------------------------------------------------------

[int]$HangulBase = 44032
[int]$HangulCount = 11172

[int]$EulerHangulCode = $HangulBase + (
    $EulerResult % $HangulCount
)

[int]$SqrtHangulCode = $HangulBase + (
    $SqrtFloor % $HangulCount
)

$EulerHangul = [string][char]$EulerHangulCode

$SqrtHangul = [string][char]$SqrtHangulCode

# ------------------------------------------------------------
# 21. LOVE JAVA HASH
# ------------------------------------------------------------

$LoveHash = Get-JavaStringHash -Text "LOVE"

$LoveLetters = 12 + 15 + 22 + 5

$LoveEnergy = $LoveHash * $LightSpeedSquared

# ------------------------------------------------------------
# 22. SAVE MATHEMATICAL REPORT
# ------------------------------------------------------------

$Report = New-Object 'System.Collections.Generic.List[string]'

$Report.Add("UNICODE DUPLICATE AND MATHEMATICAL REPORT")
$Report.Add("=========================================")
$Report.Add("DATE: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
$Report.Add("")

$Report.Add("[DUPLICATE ANALYSIS]")
$Report.Add("INPUT FILE: " + $File)
$Report.Add("TOTAL LINES: " + $Total)
$Report.Add("UNIQUE VALUES: " + $UniqueCount)
$Report.Add("DUPLICATE VALUES: " + $DuplicateCount)
$Report.Add("OUTPUT CSV: " + $Output)
$Report.Add("")

$Report.Add("[TRIANGLE]")
$Report.Add("TRIANGLE AREA: " + $TriangleArea)
$Report.Add("SIDE SQUARED: " + $SideSquared.ToString("R", $Invariant))
$Report.Add("SIDE LENGTH: " + $Side.ToString("R", $Invariant))
$Report.Add("")

$Report.Add("[INCIRCLE]")
$Report.Add("RADIUS: " + $InnerRadius.ToString("R", $Invariant))
$Report.Add("RADIUS SQUARED: " + $InnerRadiusSquared.ToString("R", $Invariant))
$Report.Add("AREA: " + $InnerArea.ToString("R", $Invariant))
$Report.Add("INTEGER FLOOR: " + $InnerInteger)
$Report.Add("DOUBLE HASH: " + $InnerHash)
$Report.Add("STRING: " + $InnerString)
$Report.Add("STRING HASH: " + $InnerStringHash)
$Report.Add("UTF8 BYTES: " + $InnerBytes.UTF8Bytes)
$Report.Add("UTF16 BYTES: " + $InnerBytes.UTF16Bytes)
$Report.Add("")

$Report.Add("[CIRCUMCIRCLE]")
$Report.Add("RADIUS: " + $OuterRadius.ToString("R", $Invariant))
$Report.Add("RADIUS SQUARED: " + $OuterRadiusSquared.ToString("R", $Invariant))
$Report.Add("AREA: " + $OuterArea.ToString("R", $Invariant))
$Report.Add("INTEGER FLOOR: " + $OuterInteger)
$Report.Add("DOUBLE HASH: " + $OuterHash)
$Report.Add("STRING: " + $OuterString)
$Report.Add("STRING HASH: " + $OuterStringHash)
$Report.Add("UTF8 BYTES: " + $OuterBytes.UTF8Bytes)
$Report.Add("UTF16 BYTES: " + $OuterBytes.UTF16Bytes)
$Report.Add("INTEGER STRING: " + $OuterIntegerString)
$Report.Add("INTEGER STRING HASH: " + $OuterIntegerHash)
$Report.Add("INTEGER UTF8 BYTES: " + $OuterIntegerBytes.UTF8Bytes)
$Report.Add("INTEGER UTF16 BYTES: " + $OuterIntegerBytes.UTF16Bytes)
$Report.Add("")

$Report.Add("[PERFECT NUMBERS AND EINSTEIN ENERGY]")

foreach ($Result in $PerfectResults) {

    $Report.Add(
        ("P={0} NUMBER={1} ENERGY_J={2}" -f
            $Result.P,
            $Result.Number,
            $Result.Energy.ToString("R", $Invariant)
        )
    )
}

$Report.Add("")
$Report.Add("[EINSTEIN 81044]")
$Report.Add("LIGHT SPEED: " + $LightSpeed)
$Report.Add("C SQUARED: " + $LightSpeedSquared.ToString("R", $Invariant))
$Report.Add("MASS: " + $Mass81044)
$Report.Add("ENERGY: " + $Energy81044.ToString("R", $Invariant))
$Report.Add("")

$Report.Add("[EULER IDENTITY]")
$Report.Add("COS(PI): " + $EulerCos.ToString("R", $Invariant))
$Report.Add("EULER RESULT: " + $EulerResult)
$Report.Add("HANGUL CODE: " + $EulerHangulCode)
$Report.Add("HANGUL CHARACTER: " + $EulerHangul)
$Report.Add("")

$Report.Add("[SQUARE ROOT]")
$Report.Add("SQRT 81044: " + $Sqrt81044.ToString("R", $Invariant))
$Report.Add("FLOOR: " + $SqrtFloor)
$Report.Add("HANGUL CODE: " + $SqrtHangulCode)
$Report.Add("HANGUL CHARACTER: " + $SqrtHangul)
$Report.Add("")

$Report.Add("[LOVE]")
$Report.Add("LOVE LETTER VALUE: " + $LoveLetters)
$Report.Add("JAVA STRING HASH: " + $LoveHash)
$Report.Add("LOVE ENERGY: " + $LoveEnergy.ToString("R", $Invariant))
$Report.Add("")

$Elapsed = (Get-Date) - $StartTime

$Report.Add("[EXECUTION]")
$Report.Add("ELAPSED: " + $Elapsed.ToString("hh\:mm\:ss"))
$Report.Add("ENCODING: UTF-16 LE")
$Report.Add("")

[System.IO.File]::WriteAllLines(
    $ReportPath,
    $Report.ToArray(),
    $UNICODE
)

# ------------------------------------------------------------
# 23. FINAL DISPLAY
# ------------------------------------------------------------

Write-Host ""
Write-Host "=============================================="
Write-Host "                COMPLETED"
Write-Host "=============================================="

Write-Host "TOTAL LINES       : $Total"
Write-Host "UNIQUE VALUES     : $UniqueCount"
Write-Host "DUPLICATE VALUES  : $DuplicateCount"

Write-Host ""
Write-Host "[CIRCUMCIRCLE]"
Write-Host "AREA              : $OuterString"
Write-Host "INTEGER           : $OuterInteger"
Write-Host "DOUBLE HASH       : $OuterHash"

Write-Host ""
Write-Host "[EULER]"
Write-Host "81044 RESULT      : $EulerResult"
Write-Host "HANGUL            : $EulerHangul"

Write-Host ""
Write-Host "[SQUARE ROOT]"
Write-Host "SQRT FLOOR        : $SqrtFloor"
Write-Host "HANGUL            : $SqrtHangul"

Write-Host ""
Write-Host "[OUTPUT FILES]"
Write-Host "CSV               : $Output"
Write-Host "REPORT            : $ReportPath"

Write-Host ""
Write-Host "ELAPSED           : $($Elapsed.ToString('hh\:mm\:ss'))"
Write-Host "ENCODING          : UTF-16 LE"
Write-Host "=============================================="
