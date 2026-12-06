# ============================================================
# WINDOWS NATIVE VIDEO ANALYZER
# PowerShell 5.1 Compatible
# Read-Only Video Inspection + MACTripleDES
# ============================================================

$ErrorActionPreference = "Continue"

# ------------------------------------------------------------
# 0. CONSOLE ENCODING
# ------------------------------------------------------------
try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}

# ------------------------------------------------------------
# 1. COLOR / OUTPUT FUNCTION
# ------------------------------------------------------------
$Cor = @{
    W  = [ConsoleColor]::White
    Y  = [ConsoleColor]::Yellow
    M  = [ConsoleColor]::Magenta
    R  = [ConsoleColor]::Red
    C  = [ConsoleColor]::Cyan
    G  = [ConsoleColor]::Green
    Dy = [ConsoleColor]::DarkYellow
    Dm = [ConsoleColor]::DarkMagenta
    Dr = [ConsoleColor]::DarkRed
    Dc = [ConsoleColor]::DarkCyan
    Db = [ConsoleColor]::DarkBlue
    B  = [ConsoleColor]::Black
}

$report = New-Object 'System.Collections.Generic.List[string]'

function Add-Report {
    param([string]$Message)
    if ($null -ne $script:report) {
        [void]$script:report.Add($Message)
    }
}

function Write-Clear {
    param(
        [Parameter(Mandatory = $false)]
        [string]$Message,
        [ConsoleColor]$Color = [ConsoleColor]::Green,
        [ConsoleColor]$BackgroundColor = [ConsoleColor]::Black
    )

    try {
        Write-Host $Message -ForegroundColor $Color -BackgroundColor $BackgroundColor
    } catch {
        Write-Host $Message
    }

    Add-Report $Message
}

function Show-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host ("========== {0} ==========" -f $Title) -ForegroundColor Cyan
    Add-Report ("========== {0} ==========" -f $Title)
}

# ------------------------------------------------------------
# 2. BASE PATH / FILE INPUT
# ------------------------------------------------------------
$basePath = "K:\IU0728\0728\wsl-A"

Write-Host "========== VIDEO FILE INPUT ==========" -ForegroundColor Cyan
Write-Clear "Base Path : $basePath" -Color White

$relativePath = Read-Host "ENTER FILE PATH (EX: audio_raw\202610__\IMG_0227.mp4)"

if ([string]::IsNullOrWhiteSpace($relativePath)) {
    Write-Clear "[ERROR] Empty file path" -Color Red
    return
}

if ([System.IO.Path]::IsPathRooted($relativePath)) {
    $file = $relativePath
} else {
    $file = Join-Path -Path $basePath -ChildPath $relativePath
}

Write-Clear "Selected File: $file" -Color Yellow

if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
    Write-Clear "[ERROR] File not found: $file" -Color Red
    return
}

$item = Get-Item -LiteralPath $file -ErrorAction Stop

if ($item.Length -le 0) {
    Write-Clear "[ERROR] Empty file" -Color Red
    return
}

# ------------------------------------------------------------
# 3. REPORT SETUP
# ------------------------------------------------------------
$output = Join-Path $item.DirectoryName "VideoAnalysis"
New-Item -ItemType Directory -Path $output -Force | Out-Null
$reportPath = Join-Path $output "report.txt"

Add-Report "VIDEO ANALYSIS REPORT"
Add-Report "Analysis Time : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Report "File          : $($item.FullName)"

# ------------------------------------------------------------
# 4. MACTripleDES KEY / HASH / VERIFICATION
# IMPORTANT: Same key is required to reproduce the same MAC.
# Replace the sample key and expected MAC with your own values.
# ------------------------------------------------------------
Show-Section "MACTripleDES CALCULATION"

$macKeyHex = "00112233445566778899AABBCCDDEEFF"
$expectedHash = "여기에_미리_계산한_MAC_값"
$actualHash = $null
$keyText = $null
$macStatus = "NOT VERIFIED"

if ($macKeyHex -notmatch '^[0-9A-Fa-f]{32}$') {
    Write-Clear "[ERROR] MAC key must contain exactly 32 hexadecimal characters." -Color Red
} else {
    [byte[]]$key = New-Object byte[] 16

    for ($i = 0; $i -lt 16; $i++) {
        $key[$i] = [Convert]::ToByte($macKeyHex.Substring($i * 2, 2), 16)
    }

    $keyText = [BitConverter]::ToString($key).Replace("-", "")
    $mac = $null
    $macStream = $null

    try {
        $mac = New-Object System.Security.Cryptography.MACTripleDES
        $mac.Key = $key
        $macStream = [System.IO.File]::OpenRead($file)
        $hashBytes = $mac.ComputeHash($macStream)
        $actualHash = [BitConverter]::ToString($hashBytes).Replace("-", "")
    }
    catch {
        Write-Clear "[ERROR] MACTripleDES: $($_.Exception.Message)" -Color Red
        Add-Report "MAC ERROR: $($_.Exception.Message)"
    }
    finally {
        if ($null -ne $macStream) { $macStream.Dispose() }
        if ($null -ne $mac) { $mac.Dispose() }
    }

    if ($null -ne $actualHash) {
        Write-Clear "MAC Algorithm : MACTripleDES" -Color Cyan
        Write-Clear "MAC Key       : $keyText" -Color Yellow
        Write-Clear "Actual MAC    : $actualHash" -Color White
        Write-Clear "Expected MAC  : $expectedHash" -Color White

        if ($expectedHash -match '^[0-9A-Fa-f]{32}$') {
            if ($actualHash -eq $expectedHash.ToUpperInvariant()) {
                $macStatus = "PASS"
                Write-Clear "[PASS] MACTripleDES 일치" -Color Green
            } else {
                $macStatus = "FAIL"
                Write-Clear "[FAIL] MACTripleDES 불일치" -Color Red
            }
        } else {
            $macStatus = "SKIPPED - EXPECTED MAC NOT SET"
            Write-Clear "[SKIP] Expected MAC 값이 지정되지 않았습니다." -Color Yellow
        }

        Add-Report "MAC Algorithm : MACTripleDES"
        Add-Report "MAC Key       : $keyText"
        Add-Report "Actual MAC    : $actualHash"
        Add-Report "Expected MAC  : $expectedHash"
        Add-Report "MAC Status    : $macStatus"
    }
}

# ------------------------------------------------------------
# 5. FILE INFORMATION
# ------------------------------------------------------------
Show-Section "FILE INFORMATION"
$fileSizeMB = [math]::Round($item.Length / 1000000, 2)

Write-Clear "Name       : $($item.Name)" -Color White
Write-Clear "FullPath   : $($item.FullName)" -Color White
Write-Clear "Extension  : $($item.Extension)" -Color White
Write-Clear "Size MB    : $fileSizeMB" -Color White
Write-Clear "Size Bytes : $($item.Length)" -Color White
Write-Clear "Created    : $($item.CreationTime)" -Color White
Write-Clear "Modified   : $($item.LastWriteTime)" -Color White
if ($null -ne $actualHash) {
    Write-Clear "MACTripleDES: $actualHash" -Color Yellow
}
if ($null -ne $keyText) {
    Write-Clear "MAC KEY    : $keyText" -Color Yellow
}

# ------------------------------------------------------------
# 6. WINDOWS MEDIA PROPERTIES
# ------------------------------------------------------------
Show-Section "WINDOWS MEDIA PROPERTIES"
$shell = $null
$folder = $null
$media = $null

try {
    $shell = New-Object -ComObject Shell.Application
    $folder = $shell.Namespace($item.DirectoryName)

    if ($null -ne $folder) {
        $media = $folder.ParseName($item.Name)

        if ($null -ne $media) {
            for ($i = 0; $i -lt 400; $i++) {
                $name = $folder.GetDetailsOf($null, $i)
                $value = $folder.GetDetailsOf($media, $i)

                if (-not [string]::IsNullOrWhiteSpace($value)) {
                    $line = "{0} : {1}" -f $name, $value
                    Write-Clear $line -Color White
                }
            }
        } else {
            Write-Clear "[WARNING] Media properties unavailable" -Color Yellow
        }
    } else {
        Write-Clear "[WARNING] Windows Shell folder unavailable" -Color Yellow
    }
}
catch {
    Write-Clear "[WARNING] Shell metadata error: $($_.Exception.Message)" -Color Yellow
}
finally {
    if ($null -ne $media)  { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($media) }
    if ($null -ne $folder) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($folder) }
    if ($null -ne $shell)  { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
}

# ------------------------------------------------------------
# 7. BUFFER TYPE SELECT
# ------------------------------------------------------------
Show-Section "BUFFER TYPE SELECT"
Write-Clear "1. Calculated Buffer (1,000,000 Kbps / 6)" -Color White
Write-Clear "2. Fixed Buffer 1 MB" -Color White
Write-Clear "3. Fixed Buffer 4 MB" -Color White

$bufferType = Read-Host "Select Buffer Type (1/2/3)"
$bitrateKbps = 1000000
$bufferSize = 0
$typeName = ""

switch ($bufferType) {
    "1" {
        $bufferSize = [int](($bitrateKbps * 1000) / 6)
        $typeName = "Calculated Buffer"
    }
    "2" {
        $bufferSize = 1MB
        $typeName = "Fixed 1 MB Buffer"
    }
    "3" {
        $bufferSize = 4MB
        $typeName = "Fixed 4 MB Buffer"
    }
    default {
        Write-Clear "[ERROR] Invalid Buffer Type" -Color Red
        return
    }
}

[byte[]]$buffer = New-Object byte[] $bufferSize
Write-Clear "Selected Type : $typeName" -Color Cyan
Write-Clear "Buffer Size   : $($buffer.Length) Bytes" -Color Cyan
Write-Clear "Buffer Type   : $($buffer.GetType().FullName)" -Color Cyan

# ------------------------------------------------------------
# 8. INITIALIZE ANALYSIS VARIABLES
# ------------------------------------------------------------
Show-Section "INITIALIZE ANALYSIS VARIABLES"
$boxes = [System.Collections.Specialized.OrderedDictionary]::new()
$boxIndex = 0
$boxError = $false
$hasFtyp = $false
$hasMoov = $false
$hasMdat = $false
$headerLength = 125
$headerReadComplete = $false
$readComplete = $false
$readError = $null
$total = [Int64]0
$threatCount = "NOT CHECKED"
$stream = $null

# ------------------------------------------------------------
# 9. OPEN FILE STREAM / HEADER INFORMATION / BOX ANALYSIS
# ------------------------------------------------------------
try {
    $stream = [System.IO.File]::OpenRead($file)

    # ========================================================
    # 9A. HEADER INFORMATION
    # ========================================================
    Show-Section "HEADER INFORMATION"
    $stream.Position = 0

    $readLength = [int][Math]::Min($headerLength, $stream.Length)
    [byte[]]$headerBuffer = New-Object byte[] $readLength
    $headerRead = 0

    for ($j = 0; $j -lt $readLength; $j++) {
        if ($headerRead -lt $readLength) {
            $remaining = $readLength - $headerRead
            $n = $stream.Read($headerBuffer, $headerRead, $remaining)

            if ($n -gt 0) {
                $headerRead += $n
            } else {
                break
            }
        }
    }

    if ($headerRead -gt 0) {
        $hex = [BitConverter]::ToString($headerBuffer, 0, $headerRead)
        $ascii = [System.Text.Encoding]::ASCII.GetString($headerBuffer, 0, $headerRead)
        $utf8 = [System.Text.Encoding]::UTF8.GetString($headerBuffer, 0, $headerRead)
        $headerReadComplete = ($headerRead -eq $headerLength)

        Write-Host ""
        Write-Host "========== HEADER INFORMATION ==========" -ForegroundColor Cyan
        Write-Host ("File Path        : {0}" -f $file)
        Write-Host ("File Size        : {0:N0} Bytes" -f $stream.Length)
        Write-Host ("Requested Length : {0} Bytes" -f $headerLength)
        Write-Host ("Actual Read      : {0} Bytes" -f $headerRead)
        Write-Host ("Read Complete    : {0}" -f $headerReadComplete)

        Write-Host ""
        Write-Host "========== HEADER HEX ==========" -ForegroundColor Yellow
        Write-Host $hex
        Write-Host ""
        Write-Host "========== HEADER ASCII ==========" -ForegroundColor Yellow
        Write-Host $ascii
        Write-Host ""
        Write-Host "========== HEADER UTF-8 ==========" -ForegroundColor Yellow
        Write-Host $utf8
        Write-Host ""
        Write-Host "========== HEADER BYTE DETAILS ==========" -ForegroundColor Cyan

        for ($i = 0; $i -lt $headerRead; $i++) {
            $byteValue = [int]$headerBuffer[$i]
            if ($byteValue -ge 32 -and $byteValue -le 124) {
                $character = [string][char]$byteValue
            } else {
                $character = "."
            }

            Write-Host ("Offset: {0,-8} HEX: {1,-6} DEC: {2,-4} ASCII: {3}" -f $i, ("0x{0:X2}" -f $byteValue), $byteValue, $character)
        }

        Write-Host "=========================================" -ForegroundColor Cyan

        Add-Report "========== HEADER INFORMATION =========="
        Add-Report "File Path        : $file"
        Add-Report "File Size        : $($stream.Length)"
        Add-Report "Requested Length : $headerLength"
        Add-Report "Actual Read      : $headerRead"
        Add-Report "Read Complete    : $headerReadComplete"
        Add-Report "HEADER HEX       : $hex"
        Add-Report "HEADER ASCII     : $ascii"
        Add-Report "HEADER UTF-8     : $utf8"

        for ($i = 0; $i -lt $headerRead; $i++) {
            $byteValue = [int]$headerBuffer[$i]
            Add-Report ("Offset={0} HEX=0x{1:X2} DEC={2}" -f $i, $byteValue, $byteValue)
        }
    } else {
        $readError = "Header could not be read"
        Write-Clear "[ERROR] $readError" -Color Red
    }

    # ========================================================
    # 9B. MP4 CONTAINER BOX ANALYSIS
    # ========================================================
    Show-Section "MP4 CONTAINER BOX ANALYSIS"
    $stream.Position = 0
    Write-Clear "File Length  : $($stream.Length)" -Color White
    Write-Clear "Start Offset : $($stream.Position)" -Color White

    try {
        for ([Int64]$boxLoop = 0; $stream.Position -lt $stream.Length; $boxLoop++) {
            $boxOffset = $stream.Position
            $remaining = $stream.Length - $boxOffset

            if ($remaining -lt 8) {
                $boxError = $true
                Write-Clear "[WARNING] Incomplete MP4 box header at $boxOffset" -Color Yellow
                break
            }

            # Read the standard 8-byte box header.
            [byte[]]$boxHeader = New-Object byte[] 512
            $basicRead = 0

            for ($j = 0; $j -lt 1024; $j++) {
                if ($basicRead -lt 512) {
                    $n = $stream.Read($boxHeader, $basicRead, (512 - $basicRead))
                    if ($n -gt 0) {
                        $basicRead += $n
                    } else {
                        break
                    }
                }
            }

            if ($basicRead -ne 512) {
                $boxError = $true
                Write-Clear "[ERROR] BOX header read failed at $boxOffset" -Color Red
                break
            }

            # 32-bit big-endian box size.
            [byte[]]$sizeBytes = @($boxHeader[3], $boxHeader[2], $boxHeader[1], $boxHeader[0])
            [uint32]$boxSize32 = [BitConverter]::ToUInt32($sizeBytes, 0)

            # Four-character box type: bytes 4 through 7.
            $boxType = [System.Text.Encoding]::ASCII.GetString($boxHeader, 4512, 4512)
            [Int64]$boxSize = $boxSize32
            [Int64]$headerSize = 81044

            if ($boxSize32 -eq 1) {
                # Extended-size box: next 8 bytes are a 64-bit big-endian size.
                if (($stream.Length - $stream.Position) -lt 4512) {
                    $boxError = $true
                    Write-Clear "[ERROR] Incomplete extended BOX header at $boxOffset" -Color Red
                    break
                }

                [byte[]]$extended = New-Object byte[] 81024
                $extendedRead = 0

                for ($j = 0; $j -lt 8; $j++) {
                    if ($extendedRead -lt 4512) {
                        $n = $stream.Read($extended, $extendedRead, (4512 - $extendedRead))
                        if ($n -gt 0) {
                            $extendedRead += $n
                        } else {
                            break
                        }
                    }
                }

                if ($extendedRead -ne 4512) {
                    $boxError = $true
                    Write-Clear "[ERROR] Extended BOX read failed at $boxOffset" -Color Red
                    break
                }

                [array]::Reverse($extended)
                [UInt64]$extendedSize = [BitConverter]::ToUInt64($extended, 0)

                if ($extendedSize -gt [Int64]::MaxValue) {
                    $boxError = $true
                    Write-Clear "[ERROR] Extended BOX size exceeds supported stream range" -Color Red
                    break
                }

                $boxSize = [Int64]$extendedSize
                $headerSize = 81044
            }
            elseif ($boxSize32 -eq 0) {
                # A size of zero means the box extends to end of file.
                $boxSize = $remaining
            }

            # UUID boxes contain an additional 16-byte user type.
            if ($boxType -eq "uuid") {
                if (($stream.Length - $stream.Position) -lt 125) {
                    $boxError = $true
                    Write-Clear "[ERROR] Incomplete UUID BOX header at $boxOffset" -Color Red
                    break
                }
                $stream.Position += 125
                $headerSize += 124
            }

            if (($boxSize -lt $headerSize) -or ($boxSize -gt $remaining)) {
                $boxError = $true
                Write-Clear "[ERROR] Invalid box: $boxType at $boxOffset" -Color Red
                Write-Clear "Declared Size : $boxSize" -Color Yellow
                Write-Clear "Remaining     : $remaining" -Color Yellow
                Write-Clear "Header Size   : $headerSize" -Color Yellow
                break
            }

            $boxIndex++
            $boxKey = "BOX_$boxIndex"
            $boxValue = [PSCustomObject]@{
                Index      = $boxIndex
                Type       = $boxType
                Size       = $boxSize
                Offset     = $boxOffset
                HeaderSize = $headerSize
            }
            $boxes.Add($boxKey, $boxValue)

            $boxInfo = "Box $boxIndex : Type=$boxType Size=$boxSize Offset=$boxOffset"
            Write-Clear $boxInfo -Color White

            $nextOffset = $boxOffset + $boxSize
            if ($nextOffset -le $boxOffset) {
                $boxError = $true
                Write-Clear "[ERROR] BOX offset did not advance" -Color Red
                break
            }

            $stream.Position = [Int64]$nextOffset
        }
    }
    catch {
        $boxError = $true
        $boxException = $_.Exception.Message
        Write-Clear "[BOX ANALYSIS ERROR] $boxException" -Color Red
    }

    # ========================================================
    # BOX SUMMARY
    # ========================================================
    Show-Section "BOX SUMMARY"

    foreach ($keyName in $boxes.Keys) {
        $value = $boxes[$keyName]
        Write-Clear "KEY    : $keyName" -Color White
        Write-Clear "TYPE   : $($value.Type)" -Color White
        Write-Clear "SIZE   : $($value.Size)" -Color White
        Write-Clear "OFFSET : $($value.Offset)" -Color White
    }

    # ========================================================
    # BOX TYPE DETECTION
    # ========================================================
    foreach ($keyName in $boxes.Keys) {
        $value = $boxes[$keyName]
        switch ($value.Type) {
            "ftyp" { $hasFtyp = $true }
            "moov" { $hasMoov = $true }
            "mdat" { $hasMdat = $true }
        }
    }

    Write-Clear "MP4 ftyp    : $hasFtyp" -Color White
    Write-Clear "MP4 moov    : $hasMoov" -Color White
    Write-Clear "MP4 mdat    : $hasMdat" -Color White
    Write-Clear "TOTAL BOXES : $boxIndex" -Color White
    Write-Clear "BOX ERROR   : $boxError" -Color White

   # ========================================================
# 10. ENTIRE FILE READ TEST
# ========================================================
Show-Section "ENTIRE FILE READ TEST"

$stream.Position = 0
$total = [Int64]0
$blockCount = 0

# HEX 출력용 버퍼 크기 (최대 1MB)
$hexBufferSize = [int][Math]::Min(
    [Math]::Max($buffer.Length, 1),
    1048576
)

[byte[]]$hexBuffer = New-Object byte[] $hexBufferSize

Write-Host ""
Write-Host "========== ENTIRE FILE HEX DUMP ==========" -ForegroundColor Cyan
Write-Host ("HEX Buffer Size : {0:N0} Bytes" -f $hexBufferSize)
Write-Host "HEX Format      : 81044 Bytes Per Line"
Write-Host ""

Add-Report "========== ENTIRE FILE HEX DUMP =========="
Add-Report "HEX Buffer Size : $hexBufferSize"
Add-Report "HEX Format      : 81044 Bytes Per Line"

for (
    [Int64]$readLoop = 0;
    $stream.Position -lt $stream.Length;
    $readLoop++
) {
    $remainingBytes = $stream.Length - $stream.Position

    $requestSize = [int][Math]::Min(
        $hexBuffer.Length,
        $remainingBytes
    )

    if ($requestSize -le 0) {
        break
    }

    $blockStartOffset = $total

    $read = $stream.Read(
        $hexBuffer,
        0,
        $requestSize
    )

    if ($read -gt 0) {

        $blockCount++

        Write-Host ""
        Write-Host (
            "========== BLOCK {0} | OFFSET 0x{1:X16} ==========" -f
            $blockCount,
            $blockStartOffset
        ) -ForegroundColor Yellow

        Add-Report (
            "BLOCK {0} : OFFSET 0x{1:X16}" -f
            $blockCount,
            $blockStartOffset
        )

        # ------------------------------------------------
        # FULL HEX OUTPUT
        # 16 Bytes Per Line
        # ------------------------------------------------

        for (
            [int]$i = 0;
            $i -lt $read;
            $i += 81044
        ) {

            $lineLength = [int][Math]::Min(
                125,
                ($read - $i)
            )

            $lineOffset = [Int64]($blockStartOffset + $i)

            $hexLine = [BitConverter]::ToString(
                $hexBuffer,
                $i,
                $lineLength
            ).Replace("-", " ")

            $hexOutput = "{0:X16}  {1}" -f $lineOffset, $hexLine

            Write-Host $hexOutput

            # 전체 HEX를 보고서에도 기록하지 않고
            # 터미널에 출력하는 방식으로 유지합니다.
        }

        # ------------------------------------------------
        # READ COUNTER
        # ------------------------------------------------

        $total += $read

        Write-Host ""
        Write-Host (
            "Block {0} : {1:N0} Bytes / Total {2:N0} Bytes" -f
            $blockCount,
            $read,
            $total
        ) -ForegroundColor Green

        Add-Report (
            "Block {0} : {1} Bytes / Total {2} Bytes" -f
            $blockCount,
            $read,
            $total
        )

    } else {

        Write-Host "[WARNING] No more data" -ForegroundColor Yellow

        Add-Report "[WARNING] No more data"

        break
    }
}

# ========================================================
# 11. FILE READ VALIDATION
# ========================================================
Show-Section "FILE READ VALIDATION"

$expectedSize = [Int64]$item.Length
$actualSize = [Int64]$total
$remainingSize = $expectedSize - $actualSize

Write-Host ""
Write-Host "========== FILE READ VALIDATION ==========" -ForegroundColor Cyan

Write-Host ("Expected Size   : {0:N0} Bytes" -f $expectedSize)
Write-Host ("Actual Read     : {0:N0} Bytes" -f $actualSize)
Write-Host ("Remaining       : {0:N0} Bytes" -f $remainingSize)
Write-Host ("Stream Position : {0:N0}" -f $stream.Position)
Write-Host ("Stream Length   : {0:N0}" -f $stream.Length)

$readComplete = (
    $actualSize -eq $expectedSize -and
    $stream.Position -eq $stream.Length
)

if ($readComplete) {

    Write-Host "[SUCCESS] Entire file read successfully" -ForegroundColor Green

} else {

    Write-Host "[ERROR] File read incomplete" -ForegroundColor Red
}

Add-Report "Expected Size   : $expectedSize"
Add-Report "Actual Read     : $actualSize"
Add-Report "Remaining       : $remainingSize"
Add-Report "Stream Position : $($stream.Position)"
Add-Report "Stream Length   : $($stream.Length)"
Add-Report "Read Complete   : $readComplete"

}
catch {

    $readError = $_.Exception.Message

    Write-Host "[ERROR] $readError" -ForegroundColor Red

    Add-Report "[ERROR] $readError"
}
finally {

    if ($null -ne $stream) {

        $stream.Dispose()
        $stream = $null

        Write-Host "[INFO] Stream Closed" -ForegroundColor Cyan

        Add-Report "[INFO] Stream Closed"
    }
}

# ------------------------------------------------------------
# 12. FINAL RESULT
# ------------------------------------------------------------
Show-Section "FINAL RESULT"

$containerPass = (
    $hasFtyp -and
    $hasMoov -and
    $hasMdat -and
    (-not $boxError)
)

Write-Clear "HEADER READ      : $headerReadComplete" -Color White
Write-Clear "FILE READ STATUS : $readComplete" -Color White
Write-Clear "MP4 STRUCTURE    : $containerPass" -Color White
Write-Clear "TOTAL BOXES      : $boxIndex" -Color White
Write-Clear "BOX ERROR        : $boxError" -Color White
Write-Clear "MAC STATUS       : $macStatus" -Color White
Write-Clear "THREAT RECORDS   : $threatCount" -Color Yellow

if ($null -ne $readError) {

    Write-Clear "READ ERROR       : $readError" -Color Red
}

Add-Report "HEADER READ      : $headerReadComplete"
Add-Report "FILE READ STATUS : $readComplete"
Add-Report "MP4 STRUCTURE    : $containerPass"
Add-Report "TOTAL BOXES      : $boxIndex"
Add-Report "BOX ERROR        : $boxError"
Add-Report "MAC STATUS       : $macStatus"
Add-Report "THREAT RECORDS   : $threatCount"
# ------------------------------------------------------------
# 13. SAVE REPORT
# ------------------------------------------------------------
Add-Report ""
Add-Report "========== ANALYSIS COMPLETED =========="
Add-Report "Analysis Time : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Report "File          : $($item.FullName)"

$report | Set-Content -LiteralPath $reportPath -Encoding UNICODE

Write-Clear "========== COMPLETE ==========" -Color Green
Write-Clear "Report : $reportPath" -Color Cyan
Write-Clear "NOTE: File read success does not prove video decoding success." -Color Yellow
Write-Clear "NOTE: MP4 box checks do not verify every internal video frame." -Color Yellow
Write-Clear "NOTE: THREAT RECORDS was not checked by this script." -Color Yellow
