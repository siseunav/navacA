#POWERSHELL.EXE
#################################################### 
# 1. BASE PATH
#################################################### 
$basePath = "K:\IU0728\0728\wsl-A"
Write-Host "========== VIDEO FILE INPUT ==========" -ForegroundColor Cyan
Write-Host "Base Path : $basePath"
$relativePath = Read-Host "ENTER FILE PATH (EX: audio_raw\202610__\IMG_0227.mp4)"
if ([string]::IsNullOrWhiteSpace($relativePath)) {
    Write-Host "[ERROR] Empty file path" -ForegroundColor Red
    return
}
if ([System.IO.Path]::IsPathRooted($relativePath)) {
    $file = $relativePath
}
else {
    $file = Join-Path -Path $basePath -ChildPath $relativePath
}
try {
    $file = [System.IO.Path]::GetFullPath($file)
}
catch {
    Write-Host "[ERROR] Invalid file path: $($_.Exception.Message)" -ForegroundColor Red
    return
}
Write-Host "Selected File: $file" -ForegroundColor Yellow
if (!(Test-Path -LiteralPath $file -PathType Leaf)) {
    Write-Host "[ERROR] File not found" -ForegroundColor Red
    return
}
$item = Get-Item -LiteralPath 
if ($item.Length -le 0) {
    Write-Host "[ERROR] Empty file" -ForegroundColor Red
    return
}
#################################################### 
# 2. REPORT SETUP
#################################################### 
$output = Join-Path $item.DirectoryName "VideoAnalysis"
New-Item -ItemType Directory -Path $output -Force | Out-Null
$reportPath = Join-Path $output "report.txt"
$report = New-Object 'System.Collections.Generic.List[string]'
function Add-Report {
    param([string]$Message)
    [void]$script:report.Add($Message)
}
function Show-Section {
    param([string]$Title)
    Write-Host "========== $Title ==========" -ForegroundColor Cyan
    Write-Host ""
    Add-Report "========== $Title =========="
}
function Write-ResultLine {
    param(
        [string]$Message,
        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )
    Write-Host $Message -ForegroundColor $Color
    Add-Report $Message
}
function Test-TextCandidate {
    param(
        [byte[]]$Data,
        [string]$EncodingName,
        [System.Text.Encoding]$EncodingObject
    )
    try {
        $decoded = $EncodingObject.GetString($Data)
        $decoded = $decoded.Trim([char]0xFEFF).Trim([char]0x0000).Trim()

        if ([string]::IsNullOrWhiteSpace($decoded) -or $decoded.Length -lt 6) {
            return $null
        }

        $printable = 0
        $letters = 0
        $badControls = 0

        for ($i = 0; $i -lt $decoded.Length; $i++) {
            $ch = $decoded[$i]
            if ([char]::IsLetter($ch)) { $letters++ }
            if ([char]::IsLetterOrDigit($ch) -or [char]::IsPunctuation($ch) -or
                [char]::IsSymbol($ch) -or $ch -eq ' ' -or $ch -eq "`t" -or
                $ch -eq "`r" -or $ch -eq "`n") {
                $printable++
            }
            else {
                $badControls++
            }
        }

        $ratio = $printable / [double]$decoded.Length
        if ($ratio -lt 0.85 -or $letters -lt 3 -or $badControls -gt 0) {
            return $null
        }

        return [PSCustomObject]@{
            Encoding = $EncodingName
            Text = $decoded
            Confidence = [Math]::Round($ratio * 100, 1)
        }
    }
    catch {
        return $null
    }
}

function Find-ReadableTextEncoding {
    param([byte[]]$Data)

    if ($null -eq $Data -or $Data.Length -eq 0) {
        return $null
    }

    $utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
    $unicodeStrict = New-Object System.Text.UnicodeEncoding($false, $false, $true)
    $bigEndianStrict = New-Object System.Text.UnicodeEncoding($true, $false, $true)
    $asciiStrict = [System.Text.Encoding]::GetEncoding(
        20127,
        [System.Text.EncoderExceptionFallback]::new(),
        [System.Text.DecoderExceptionFallback]::new()
    )

    $tests = @(
        (Test-TextCandidate -Data $Data -EncodingName 'UTF-8' -EncodingObject $utf8Strict),
        (Test-TextCandidate -Data $Data -EncodingName 'UTF-16 LE' -EncodingObject $unicodeStrict),
        (Test-TextCandidate -Data $Data -EncodingName 'UTF-16 BE' -EncodingObject $bigEndianStrict),
        (Test-TextCandidate -Data $Data -EncodingName 'ASCII' -EncodingObject $asciiStrict)
    )

    foreach ($test in $tests) {
        if ($null -ne $test) { return $test }
    }

    return $null
}

function Convert-BytesToReadableText {
    param(
        [byte[]]$Data,
        [int]$Offset,
        [int]$Count
    )

    if ($null -eq $Data -or $Count -le 0) {
        return '[No data]'
    }

    try {
        [byte[]]$slice = New-Object byte[] $Count
        [Array]::Copy($Data, $Offset, $slice, 0, $Count)
        $candidate = Find-ReadableTextEncoding -Data $slice

        if ($null -ne $candidate) {
            return (' {2}' -f $candidate.Encoding, $candidate.Confidence, $candidate.Text)
        }

        return ''
    }
    catch {
        return ('[Text detection failed: {0}]' -f $_.Exception.Message)
    }
}

function Convert-InputToByteArray {
    param(
        [string]$InputText,
        [string]$InputFormat
    )

    $clean = $InputText.Trim()
    if ([string]::IsNullOrWhiteSpace($clean)) {
        throw 'No input data was entered.'
    }

    [byte[]]$result = @()

    switch ($InputFormat) {
        '1' {
            $bits = $clean -replace '[\s,;:_-]', ''
            if ($bits -notmatch '^[01]+$') {
                throw 'Binary input may contain only 0, 1 and separators. Example: 01001000 01101001'
            }
            if ($bits.Length -eq 0 -or ($bits.Length % 8) -ne 0) {
                throw 'Binary input must contain a multiple of 8 bits. Example: 01001000 01101001'
            }
            if (($bits.Length / 8) -gt 65536) { throw 'Input is too large. Maximum is 65,536 bytes.' }
            $list = New-Object 'System.Collections.Generic.List[byte]'
            for ($i = 0; $i -lt $bits.Length; $i += 8) {
                $piece = $bits.Substring($i, 8)
                $value = [Convert]::ToInt32($piece, 2)
                $list.Add([byte]$value)
            }
            $result = $list.ToArray()
        }
        '2' {
             $hex = $clean -replace '(?i)0x', ''
            $hex = $hex -replace '[\s,;:_-]', ''
            if ($hex -notmatch '^[0-9A-Fa-f]+$') {
                throw 'HEX input may contain only hexadecimal digits and separators.'
            }
            if ($hex.Length -eq 0 -or ($hex.Length % 2) -ne 0) {
                throw 'HEX input must contain an even number of hexadecimal digits.'
            }
            if (($hex.Length / 2) -gt 65536) { throw 'Input is too large. Maximum is 65,536 bytes.' }
            $list = New-Object 'System.Collections.Generic.List[byte]'
            for ($i = 0; $i -lt $hex.Length; $i += 2) {
                $pair = $hex.Substring($i, 2)
                $list.Add([Convert]::ToByte($pair, 16))
            }
            $result = $list.ToArray()
        }
        '3' {
            # Decimal byte values: 72 105 or 72,105; each value must be 0..255.
            $tokens = @($clean -split '[,;\s]+' | Where-Object { $_ -ne '' })
            if ($tokens.Count -gt 65536) { throw 'Input is too large. Maximum is 65,536 bytes.' }
            $list = New-Object 'System.Collections.Generic.List[byte]'
            foreach ($token in $tokens) {
                $number = 0
                if (-not [int]::TryParse($token, [ref]$number)) {
                    throw "Invalid decimal byte value: $token"
                }
                if ($number -lt 0 -or $number -gt 255) {
                    throw "Decimal byte must be from 0 to 255: $token"
                }
                $list.Add([byte]$number)
            }
            $result = $list.ToArray()
        }
        '4' {
            # Base64.
            try { $result = [Convert]::FromBase64String(($clean -replace '\s', '')) }
            catch { throw 'Invalid Base64 input.' }
            if ($result.Length -gt 65536) { throw 'Input is too large. Maximum is 65,536 bytes.' }
        }
        default { throw 'Unknown input format.' }
    }

    return ,$result
}

function Invoke-UniversalDataDecoder {
    Show-Section 'UNIVERSAL DATA DECODER'
    Write-Host 'Choose the input format:'
    Write-Host '1. Binary (8-bit groups)'
    Write-Host '2. HEX (hexadecimal)'
    Write-Host '3. Decimal bytes (0-255)'
    Write-Host '4. Base64'
    Write-Host '5. Skip'

    $format = Read-Host 'Select format (1/2/3/4/5)'
    if ($format -eq '5' -or [string]::IsNullOrWhiteSpace($format)) {
        Write-ResultLine 'Universal decoder skipped.' Yellow
        return
    }

    $inputText = Read-Host 'Paste data (maximum 65,536 decoded bytes)'

    try {
        [byte[]]$decodedBytes = Convert-InputToByteArray -InputText $inputText -InputFormat $format
        Write-ResultLine ('Input bytes : {0}' -f $decodedBytes.Length) Green
        Write-ResultLine ('HEX         : {0}' -f [BitConverter]::ToString($decodedBytes))

        $binaryPreview = ''
        $previewLength = [Math]::Min(32, $decodedBytes.Length)
        for ($i = 0; $i -lt $previewLength; $i++) {
            $binaryPreview += [Convert]::ToString([int]$decodedBytes[$i], 2).PadLeft(8, '0') + ' '
        }
        Write-ResultLine ('BINARY      : ' + $binaryPreview.Trim())

        Show-Section 'CHARACTER ENCODING TEST'
        $candidate = Find-ReadableTextEncoding -Data $decodedBytes
        if ($null -ne $candidate) {
            Write-ResultLine ('Detected Encoding : ' + $candidate.Encoding) Green
            Write-ResultLine ('Text Confidence   : ' + $candidate.Confidence + '%') Green
            Write-ResultLine ('READABLE TEXT      : ' + $candidate.Text) Green
            Add-Report ('Universal Decoder Encoding: ' + $candidate.Encoding)
            Add-Report ('Universal Decoder Text: ' + $candidate.Text)
        }
        else {
            Write-ResultLine 'UTF-8 / UTF-16 LE / UTF-16 BE / ASCII: no reliable readable text detected.' Yellow
            Write-ResultLine 'Classification : BINARY OR COMPRESSED / ENCRYPTED DATA' Yellow
            Write-ResultLine 'Note : Encoding detection cannot decrypt encrypted data or decompress video payloads.' Yellow
            Add-Report 'Universal Decoder: no reliable readable text detected; classified as binary.'
        }
    }
    catch {
        Write-ResultLine ('[DECODER ERROR] ' + $_.Exception.Message) Red
        Add-Report ('Universal Decoder Error: ' + $_.Exception.Message)
    }
}

# ------------------------------------------------------------
# 3. FILE INFORMATION
# ------------------------------------------------------------

Show-Section "FILE INFORMATION"

$hashText = "NOT CALCULATED"

try {
    $hash = Get-FileHash -LiteralPath $file -Algorithm SHA256 -ErrorAction Stop
    $hashText = $hash.Hash
}
catch {
    Write-Host "[WARNING] SHA256 failed: $($_.Exception.Message)" -ForegroundColor Yellow
}

# Keep the formatted MB value as text. No Int32/Decimal conversion.
$fileSizeMB = "{0:F2}" -f ($item.Length / 1048576.0)

Write-ResultLine "Name       : $($item.Name)"
Write-ResultLine "FullPath   : $($item.FullName)"
Write-ResultLine "Extension  : $($item.Extension)"
Write-ResultLine "Size       : $fileSizeMB MB"
Write-ResultLine "Bytes      : $($item.Length)"
Write-ResultLine "Created    : $($item.CreationTime)"
Write-ResultLine "Modified   : $($item.LastWriteTime)"
Write-ResultLine "SHA256     : $hashText"

# ------------------------------------------------------------
# 4. WINDOWS SHELL MEDIA PROPERTIES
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
                $propertyName = $folder.GetDetailsOf($null, $i)
                $propertyValue = $folder.GetDetailsOf($media, $i)

                if (![string]::IsNullOrWhiteSpace($propertyValue)) {
                    $line = "{0} : {1}" -f $propertyName, $propertyValue
                    Write-ResultLine $line
                }
            }
        }
        else {
            Write-ResultLine "[WARNING] Windows Shell could not read media properties" Yellow
        }
    }
    else {
        Write-ResultLine "[WARNING] Windows Shell folder metadata unavailable" Yellow
    }
}
catch {
    Write-ResultLine "[WARNING] Shell metadata error: $($_.Exception.Message)" Yellow
}
finally {
    if ($null -ne $media) {
        try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($media) } catch {}
    }
    if ($null -ne $folder) {
        try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($folder) } catch {}
    }
    if ($null -ne $shell) {
        try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch {}
    }
}

# ------------------------------------------------------------
# 5. OPTIONAL FULL MEDIA ANALYSIS (FFPROBE)
# ------------------------------------------------------------

Show-Section "FULL MEDIA ANALYSIS - FFPROBE"

$ffprobe = $null

$ffprobeCandidates = @(
    "C:\ffmpeg\bin\ffprobe.exe",
    "C:\Program Files\ffmpeg\bin\ffprobe.exe",
    "C:\Program Files\FFmpeg\bin\ffprobe.exe"
)

for ($i = 0; $i -lt $ffprobeCandidates.Count; $i++) {
    $candidate = $ffprobeCandidates[$i]
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        $ffprobe = $candidate
        break
    }
}

if ($null -eq $ffprobe) {
    $command = Get-Command ffprobe.exe -ErrorAction SilentlyContinue
    if ($null -ne $command) {
        $ffprobe = $command.Source
    }
}

if ($null -eq $ffprobe) {
    Write-ResultLine "[WARNING] ffprobe.exe not found. Native checks will continue." Yellow
}
else {
    Write-ResultLine "FFPROBE : $ffprobe"

    try {
        $mediaJson = & $ffprobe `
            -v error `
            -show_format `
            -show_streams `
            -show_chapters `
            -show_programs `
            -show_private_data `
            -of json `
            "$file" 2>&1

        $ffprobeExitCode = $LASTEXITCODE

        if ($ffprobeExitCode -ne 0) {
            throw "FFPROBE returned error code: $ffprobeExitCode"
        }

        $mediaInfo = ($mediaJson -join "`n") | ConvertFrom-Json
        $mediaJsonPath = Join-Path $output "full_media_analysis.json"

        $mediaInfo |
            ConvertTo-Json -Depth 100 |
            Set-Content -LiteralPath $mediaJsonPath -Encoding UTF8

        Write-ResultLine "JSON : $mediaJsonPath" Green

        Write-Host "[FORMAT INFORMATION]" -ForegroundColor Yellow
        Add-Report ""
        Add-Report "[FORMAT INFORMATION]"

        if ($null -ne $mediaInfo.format) {
            foreach ($property in $mediaInfo.format.PSObject.Properties) {
                Write-ResultLine ("{0} : {1}" -f $property.Name, $property.Value)
            }
        }

        Write-Host "[STREAM INFORMATION]" -ForegroundColor Yellow
        Add-Report ""
        Add-Report "[STREAM INFORMATION]"

        foreach ($streamInfo in $mediaInfo.streams) {
            Write-ResultLine "----------------------------------------"
            Write-ResultLine "STREAM INDEX : $($streamInfo.index)"
            Write-ResultLine "STREAM TYPE  : $($streamInfo.codec_type)"
            Write-ResultLine "CODEC        : $($streamInfo.codec_name)"
            Write-ResultLine "CODEC LONG   : $($streamInfo.codec_long_name)"
            Write-ResultLine "PROFILE      : $($streamInfo.profile)"
            Write-ResultLine "BITRATE      : $($streamInfo.bit_rate)"
            Write-ResultLine "DURATION     : $($streamInfo.duration)"

            foreach ($property in $streamInfo.PSObject.Properties) {
                Write-ResultLine ("{0} : {1}" -f $property.Name, $property.Value)
            }
        }

        Write-Host "[CHAPTER INFORMATION]" -ForegroundColor Yellow
        Add-Report ""
        Add-Report "[CHAPTER INFORMATION]"

        foreach ($chapter in $mediaInfo.chapters) {
            Write-ResultLine "Chapter $($chapter.id) : Start=$($chapter.start_time) End=$($chapter.end_time)"
            foreach ($property in $chapter.PSObject.Properties) {
                Write-ResultLine ("{0} : {1}" -f $property.Name, $property.Value)
            }
        }

        Write-Host "[PROGRAM INFORMATION]" -ForegroundColor Yellow
        Add-Report ""
        Add-Report "[PROGRAM INFORMATION]"

        foreach ($program in $mediaInfo.programs) {
            foreach ($property in $program.PSObject.Properties) {
                Write-ResultLine ("{0} : {1}" -f $property.Name, $property.Value)
            }
        }

        Write-ResultLine "[SUCCESS] FFPROBE analysis completed" Green
    }
    catch {
        Write-ResultLine "[MEDIA ANALYSIS ERROR] $($_.Exception.Message)" Red
    }
}

# ------------------------------------------------------------
# 6. BUFFER TYPE SELECT
# ------------------------------------------------------------

Show-Section "BUFFER TYPE SELECT"

Write-Host "1. Calculated Buffer (theoretical value, capped at 4 MB)"
Write-Host "2. Fixed Buffer 1 MB"
Write-Host "3. Fixed Buffer 4 MB"

$bufferType = Read-Host "Select Buffer Type (1/2/3)"
$bitrateKbps = 1000000000.0
$calculatedBuffer = ($bitrateKbps * 1000.0) / 6.0

$bufferSize = 0
$typeName = ""

switch ($bufferType) {
    "1" {
        $bufferSize = 4MB
        $typeName = "Calculated Buffer (4 MB allocation safety cap)"
        Write-Host ("Theoretical Buffer : {0:N3} Bytes" -f $calculatedBuffer)
        Add-Report ("Theoretical Buffer : {0:N3} Bytes" -f $calculatedBuffer)
        Write-Host "Allocated Buffer   : 4 MB (safety cap)"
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
        Write-Host "[ERROR] Invalid Buffer Type" -ForegroundColor Red
        return
    }
}

[byte[]]$buffer = New-Object byte[] $bufferSize

Write-ResultLine "Selected Type : $typeName"
Write-ResultLine "Buffer Size   : $($buffer.Length) Bytes"
Write-ResultLine "Buffer Type   : $($buffer.GetType().FullName)"

# ------------------------------------------------------------
# 7. INITIALIZE ANALYSIS VARIABLES
# ------------------------------------------------------------

$boxes = New-Object 'System.Collections.Generic.List[object]'

$boxIndex = 0
$boxError = $false

$hasFtyp = $false
$hasMoov = $false
$hasMdat = $false

$headerReadComplete = $false
$readComplete = $false
$readError = $null
$headerRead = 0
$total = 0
$blockCount = 0

$threatCount = "NOT CHECKED"
$stream = $null

# ------------------------------------------------------------
# 8. OPEN FILE STREAM
# ------------------------------------------------------------

Show-Section "OPEN FILE STREAM"

try {
    $stream = [System.IO.File]::Open(
        $file,
        [System.IO.FileMode]::Open,
        [System.IO.FileAccess]::Read,
        [System.IO.FileShare]::Read
    )

    Write-ResultLine "Stream Opened : TRUE" Green
    Write-ResultLine "Stream Length : $($stream.Length)"
}
catch {
    Write-ResultLine "[ERROR] Cannot open file stream: $($_.Exception.Message)" Red
    $readError = $_.Exception.Message
}

# ------------------------------------------------------------
# 9. HEADER INFORMATION
# ------------------------------------------------------------

if ($null -ne $stream) {
    Show-Section "HEADER INFORMATION"

    $stream.Position = 0
    $headerLength = 256
    $readLength = $headerLength

    if ($readLength -gt $buffer.Length) {
        $readLength = $buffer.Length
    }
    if ($readLength -gt $stream.Length) {
        $readLength = [int]$stream.Length
    }

    [byte[]]$headerBuffer = New-Object byte[] $readLength

    Write-ResultLine "Requested Header : $headerLength Bytes"
    Write-ResultLine "Actual Read Size : $readLength Bytes"
 
    $headerRead = 0
    for ($i = 0; $i -lt $readLength; $i++) {
        $n = $stream.Read($headerBuffer, $i, 1)
        if ($n -le 0) {
            break
        }
        $headerRead += $n
    }

    Write-ResultLine "Header Read : $headerRead Bytes"

    if ($headerRead -gt 0) {
        Show-Section "HEADER HEX, ASCII AND TEXT DETECTION"

        for ($i = 0; $i -lt $headerRead; $i += 16) {
            $count = [Math]::Min(16, $headerRead - $i)

            $hex = [BitConverter]::ToString($headerBuffer, $i, $count)
            $ascii = ""

            for ($j = 0; $j -lt $count; $j++) {
                $value = $headerBuffer[$i + $j]

                if ($value -ge 32 -and $value -le 126) {
                    $ascii += [char]$value
                }
                else {
                    $ascii += "."
                }
            }

            $offset = "{0:X8}" -f $i
            $line = "{0}  {1,-47}  {2}" -f $offset, $hex, $ascii
            Write-ResultLine $line

            $decodedText = Convert-BytesToReadableText -Data $headerBuffer -Offset $i -Count $count
            Write-ResultLine ("TEXT DETECTION: " + $decodedText) Cyan
        }

        $headerReadComplete = ($headerRead -eq $headerLength)
        Write-ResultLine "Header Read Complete : $headerReadComplete"
    }
    else {
        Write-ResultLine "[ERROR] Header could not be read" Red
        $headerReadComplete = $false
    }
}

# ------------------------------------------------------------
# 10. MP4 CONTAINER BOX ANALYSIS
# ------------------------------------------------------------

if ($null -ne $stream) {
    Show-Section "MP4 CONTAINER BOX ANALYSIS"

    $stream.Position = 0

    Write-ResultLine "File Length  : $($stream.Length)"
    Write-ResultLine "Start Offset : $($stream.Position)"

    try {
          for (
            $boxLoopPosition = 0;
            $boxLoopPosition -lt $stream.Length;
            $boxLoopPosition = $stream.Position
        ) {
            $boxOffset = $stream.Position
            $remaining = $stream.Length - $boxOffset

            if ($remaining -lt 8) {
                $boxError = $true
                Write-ResultLine "[WARNING] Incomplete MP4 box header at $boxOffset" Yellow
                break
            }

            [byte[]]$boxHeader = New-Object byte[] 8
            $headerBytesRead = $stream.Read($boxHeader, 0, 8)

            if ($headerBytesRead -ne 8) {
                $boxError = $true
                Write-ResultLine "[ERROR] BOX header read failed at $boxOffset" Red
                break
            }

            $sizeHex = [BitConverter]::ToString($boxHeader, 0, 4).Replace("-", "")
            $boxSize = [Convert]::ToUInt32($sizeHex, 16)

            $boxType = [System.Text.Encoding]::ASCII.GetString($boxHeader, 4, 4)
            $headerSize = 8

             if ($boxSize -eq 1) {
                if (($stream.Length - $stream.Position) -lt 8) {
                    $boxError = $true
                    Write-ResultLine "[ERROR] Incomplete extended BOX header at $boxOffset" Red
                    break
                }

                [byte[]]$extended = New-Object byte[] 8
                $extendedBytesRead = $stream.Read($extended, 0, 8)

                if ($extendedBytesRead -ne 8) {
                    $boxError = $true
                    Write-ResultLine "[ERROR] Extended BOX read failed" Red
                    break
                }

                [Array]::Reverse($extended)
                $boxSize = [BitConverter]::ToUInt64($extended, 0)
                $headerSize = 16
            }
            elseif ($boxSize -eq 0) {
                # A size of zero means this box extends to EOF.
                $boxSize = $remaining
            }

            # UUID boxes have an additional 16-byte user type field.
            if ($boxType -eq "uuid") {
                if (($stream.Length - $stream.Position) -lt 16) {
                    $boxError = $true
                    Write-ResultLine "[ERROR] Incomplete UUID BOX header at $boxOffset" Red
                    break
                }

                $stream.Position = $stream.Position + 16
                $headerSize += 16
            }

            if (($boxSize -lt $headerSize) -or ($boxSize -gt $remaining)) {
                $boxError = $true
                Write-ResultLine "[ERROR] Invalid box: $boxType at $boxOffset" Red
                Write-ResultLine "Declared Size : $boxSize"
                Write-ResultLine "Remaining     : $remaining"
                Write-ResultLine "Header Size   : $headerSize"
                break
            }

            $boxIndex++

            $boxInfoObject = [PSCustomObject]@{
                Index      = $boxIndex
                Type       = $boxType
                Size       = $boxSize
                Offset     = $boxOffset
                HeaderSize = $headerSize
            }

            [void]$boxes.Add($boxInfoObject)

            Write-ResultLine ("BOX {0} : Type={1} Size={2} Offset={3}" -f `
                $boxIndex, $boxType, $boxSize, $boxOffset)

            # Move to the next top-level box.
            $nextOffset = $boxOffset + $boxSize

            if ($nextOffset -le $boxOffset) {
                $boxError = $true
                Write-ResultLine "[ERROR] BOX offset did not advance" Red
                break
            }

            $stream.Position = $nextOffset
        }
    }
    catch {
        $boxError = $true
        Write-ResultLine "[BOX ANALYSIS ERROR] $($_.Exception.Message)" Red
    }

 
    Show-Section "BOX SUMMARY"

    foreach ($box in $boxes) {
        Write-ResultLine "KEY    : BOX_$($box.Index)"
        Write-ResultLine "TYPE   : $($box.Type)"
        Write-ResultLine "SIZE   : $($box.Size)"
        Write-ResultLine "OFFSET : $($box.Offset)"

        switch ($box.Type) {
            "ftyp" { $hasFtyp = $true }
            "moov" { $hasMoov = $true }
            "mdat" { $hasMdat = $true }
        }
    }

    Write-ResultLine "MP4 ftyp : $hasFtyp"
    Write-ResultLine "MP4 moov : $hasMoov"
    Write-ResultLine "MP4 mdat : $hasMdat"
    Write-ResultLine "TOTAL BOXES : $boxIndex"
    Write-ResultLine "BOX ERROR   : $boxError"
}

# ------------------------------------------------------------
# 11. ENTIRE FILE READ TEST
# ------------------------------------------------------------

if ($null -ne $stream) {
    Show-Section "ENTIRE FILE READ TEST"

    $stream.Position = 0
    $total = 0
    $blockCount = 0

    try {
        # FOR loop continues while the stream position is before EOF.
        for (
            $position = 0;
            $position -lt $stream.Length;
            $position = $stream.Position
        ) {
            $remainingBytes = $stream.Length - $stream.Position
            $requestSize = $buffer.Length

            if ($remainingBytes -lt $requestSize) {
                # Safe: remainingBytes is smaller than the <= 4 MB buffer.
                $requestSize = [int]$remainingBytes
            }

            $read = $stream.Read($buffer, 0, $requestSize)

            if ($read -le 0) {
                Write-ResultLine "[WARNING] No more data returned by stream" Yellow
                break
            }

            $total += $read
            $blockCount++

            # Show first 32 bytes of each block, not millions of bytes.
            $previewCount = $read
            if ($previewCount -gt 32) {
                $previewCount = 32
            }

            $hexPreview = [BitConverter]::ToString($buffer, 0, $previewCount)

            $line = "Block {0} | Read {1:N0} Bytes | Total {2:N0} Bytes | HEX {3}" -f `
                $blockCount, $read, $total, $hexPreview

            Write-Host $line[3]
            Add-Report $line

            # Test the preview for genuine UNICODE text; never force binary video bytes into text.
            $decodedPreview = Convert-BytesToReadableText -Data $buffer -Offset 0 -Count $previewCount
            $decodedLine = "20" + $decodedPreview
            Write-Host $decodedLine -ForegroundColor Cyan
            Add-Report $decodedLine
        }
    }
    catch {
        $readError = $_.Exception.Message
        Write-ResultLine "[ERROR] File read failed: $readError" Red
    }

    # --------------------------------------------------------
    # 12. FILE READ VALIDATION
    # --------------------------------------------------------

    Show-Section "FILE READ VALIDATION"

    $expectedSize = $item.Length
    $actualSize = $total
    $remainingSize = $expectedSize - $actualSize

    Write-ResultLine "Expected Size : $expectedSize Bytes"
    Write-ResultLine "Actual Read   : $actualSize Bytes"
    Write-ResultLine "Remaining     : $remainingSize Bytes"
    Write-ResultLine "Stream Position : $($stream.Position)"
    Write-ResultLine "Stream Length   : $($stream.Length)"

    $readComplete = (
        $actualSize -eq $expectedSize -and
        $stream.Position -eq $stream.Length
    )

    if ($readComplete) {
        Write-ResultLine "[SUCCESS] Entire file read successfully" Green
    }
    else {
        Write-ResultLine "[ERROR] File read incomplete" Red
    }

    $stream.Dispose()
    $stream = $null
    Write-ResultLine "Stream Closed : TRUE"
}

# ------------------------------------------------------------
# 13. FINAL RESULT
# ------------------------------------------------------------

Show-Section "FINAL RESULT"

$containerPass = (
    $hasFtyp -and
    $hasMoov -and
    $hasMdat -and
    !$boxError
)

Write-ResultLine "HEADER READ      : $headerReadComplete"
Write-ResultLine "FILE READ STATUS : $readComplete"
Write-ResultLine "MP4 STRUCTURE    : $containerPass"
Write-ResultLine "TOTAL BOXES      : $boxIndex"
Write-ResultLine "BOX ERROR        : $boxError"
Write-ResultLine "THREAT RECORDS   : $threatCount"

if ($null -ne $readError) {
    Write-ResultLine "READ ERROR       : $readError" Red
}

# ------------------------------------------------------------
# 14. UNIVERSAL DATA DECODER (BINARY / HEX / DECIMAL / BASE64)
# ------------------------------------------------------------

Invoke-UniversalDataDecoder

# ------------------------------------------------------------
# 15. INSTAGRAM PERSONAL ACCOUNT MODULE
# ------------------------------------------------------------

Show-Section "INSTAGRAM PERSONAL ACCOUNT"

function Start-InstagramManualUpload {
    param(
        [Parameter(Mandatory = $true)]
        [string]$VideoPath
    )

    Write-Host "`n========== INSTAGRAM MANUAL UPLOAD ==========" -ForegroundColor Cyan

    if (!(Test-Path -LiteralPath $VideoPath -PathType Leaf)) {
        Write-Host "[ERROR] Video file not found" -ForegroundColor Red
        return
    }

    $videoItem = Get-Item -LiteralPath $VideoPath

    Write-Host "Account Type : Personal account"
    Write-Host "Video Name   : $($videoItem.Name)"
    Write-Host "Video Size   : $($videoItem.Length) Bytes"
    Write-Host "Video Path   : $($videoItem.FullName)"

    Write-Host ""
    Write-Host "SECURITY CHECK"
    Write-Host "1. This module does not ask for your Instagram password."
    Write-Host "2. This module does not read browser cookies or session tokens."
    Write-Host "3. This module does not automatically upload or publish."
    Write-Host "4. You must select the video and confirm the post yourself."

    $confirm = Read-Host "Open Instagram website for manual upload? (Y/N)"

    if ($confirm -notmatch '^(Y|YES)$') {
        Write-Host "Instagram launch cancelled" -ForegroundColor Yellow
        return
    }

    try {
        Start-Process "https://www.instagram.com/"
        Write-Host "[SUCCESS] Instagram website opened" -ForegroundColor Green
        Write-Host "Select the video manually in Instagram."
        Write-Host "Check the preview, audience, caption and final post before publishing."
    }
    catch {
        Write-Host "[ERROR] Could not open Instagram: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "1. Open Instagram for manual upload"
Write-Host "2. Skip Instagram"

$instagramChoice = Read-Host "Select Instagram Option (1/2)"

if ($instagramChoice -eq "1") {
    Start-InstagramManualUpload -VideoPath $file
}
else {
    Write-Host "Instagram module skipped" -ForegroundColor Yellow
}

# ------------------------------------------------------------
# 16. SAVE REPORT
# ------------------------------------------------------------

Add-Report ""
Add-Report "========== ANALYSIS COMPLETED =========="
Add-Report "Analysis Time : $(Get-Date)"
Add-Report "File : $($item.FullName)"
Add-Report "File Size Bytes : $($item.Length)"
Add-Report "SHA256 : $hashText"
Add-Report "Header Read Complete : $headerReadComplete"
Add-Report "File Read Complete : $readComplete"
Add-Report "MP4 Structure Pass : $containerPass"
Add-Report "Total Boxes : $boxIndex"
Add-Report "BOX Error : $boxError"
Add-Report "Threat Records : $threatCount"
Add-Report "Instagram Mode : Manual launch only"

try {
    $report | Set-Content -LiteralPath $reportPath -Encoding UTF8
    Write-Host "========== COMPLETE ==========" -ForegroundColor Green
    Write-Host "Report : $reportPath" -ForegroundColor Yellow
}
catch {
    Write-Host "[ERROR] Report save failed: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "IMPORTANT:"
Write-Host "- Full file read success does not prove that the video can be decoded."
Write-Host "- MP4 top-level BOX checks do not validate every internal video frame."
Write-Host "- FFPROBE, when installed, provides codec and stream-level diagnostics."
Write-Host "- THREAT RECORDS was not checked by this script."
Write-Host "- Instagram posting is manual; no automatic upload is performed."
