# ============================================================
# Mojibake / Cipher Decoder - Final Version
# - Auto BOM detection (UTF-16LE/BE, UTF-8)
# - Robust token extraction (trims CR/LF/BOM/ZW chars)
# - Fallback to all non-ASCII tokens if 20/c pattern fails
# - Deduplicated (Country, Keyword) output
# - Logging + garbled_dump.txt for diagnostics
# ============================================================

param(
    [string]$InputFile  = "K:\IU0728\0728\wsl-A\audio_raw\202611_e\VideoAnalysis\report.txt",
    [string]$OutputFile = "K:\IU0728\0728\wsl-A\VideoAnalysis\recode.txt",
    [string]$LogFile    = "K:\IU0728\0728\wsl-A\VideoAnalysis\decode.log",
    [int]$TopN          = 3,
    [int]$MinLength     = 3,
    [int]$MaxGarbled    = 0,
    [int]$DelayMs       = 120,
    [string]$InputEncoding  = "UNICODE",
    [string]$OutputEncoding = "UNICODE",
    [switch]$SkipTranslation
)

$ErrorActionPreference = 'Continue'

# ------------------------------------------------------------
# Logging helper
# ------------------------------------------------------------
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$timestamp] [$Level] $Message"
    try {
        $logDir = Split-Path -Parent $LogFile
        if ($logDir -and -not (Test-Path $logDir)) {
            New-Item -ItemType Directory -Path $logDir -Force | Out-Null
        }
        Add-Content -Path $LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    } catch {}
    switch ($Level) {
        "ERROR" { Write-Host $line -ForegroundColor Red }
        "WARN"  { Write-Host $line -ForegroundColor Yellow }
        default { Write-Host $line }
    }
}

try {
    Write-Log "=== Script started ==="
    Write-Log "PowerShell: $($PSVersionTable.PSVersion)"
    Write-Log "InputFile:  $InputFile"
    Write-Log "OutputFile: $OutputFile"
    Write-Log "LogFile:    $LogFile"

    # ------------------------------------------------------------
    # Validate paths
    # ------------------------------------------------------------
    $drive = Split-Path -Qualifier $InputFile
    if ($drive -and -not (Test-Path "$drive\")) {
        Write-Log "Drive $drive is not available." "ERROR"
        return
    }

    if (-not (Test-Path $InputFile)) {
        Write-Log "Input file not found: $InputFile" "ERROR"
        return
    }

    # ------------------------------------------------------------
    # Register code pages provider (needed for euc-kr, gbk, etc.)
    # ------------------------------------------------------------
    try {
        [System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance)
        Write-Log "Code pages provider registered."
    } catch {
        Write-Log "Code pages provider not available (OK on Windows PowerShell 5.1)." "WARN"
    }

    # ------------------------------------------------------------
    # Read input file with auto-encoding detection (BOM peek)
    # ------------------------------------------------------------
    Write-Log "Reading input file..."

    $fs = [System.IO.File]::OpenRead($InputFile)
    $bom = New-Object byte[] 4
    $read = $fs.Read($bom, 0, 4)
    $fs.Close()

    $detectedEnc = $InputEncoding
    if ($read -ge 2 -and $bom[0] -eq 0xFF -and $bom[1] -eq 0xFE) {
        $detectedEnc = 'UNICODE'
        Write-Log "Detected UTF-16LE BOM."
    } elseif ($read -ge 2 -and $bom[0] -eq 0xFE -and $bom[1] -eq 0xFF) {
        $detectedEnc = 'BIGENDIANUNICODE'
        Write-Log "Detected UTF-16BE BOM."
    } elseif ($read -ge 3 -and $bom[0] -eq 0xEF -and $bom[1] -eq 0xBB -and $bom[2] -eq 0xBF) {
        $detectedEnc = 'UTF8'
        Write-Log "Detected UTF-8 BOM."
    } else {
        Write-Log "No BOM detected. Using user-specified encoding: $InputEncoding"
    }

    $content = Get-Content -Path $InputFile -Raw -Encoding $detectedEnc
    Write-Log "Read $($content.Length) characters using $detectedEnc."

    # ------------------------------------------------------------
    # Extract garbled strings (robust: trims CR/BOM/ZW chars)
    # ------------------------------------------------------------
    Write-Log "Extracting garbled strings..."
    $tokens = $content -split '\s+' | Where-Object { $_ -match '\S' }
    Write-Log "Found $($tokens.Count) tokens."

    # Normalize tokens: trim CR, LF, BOM, zero-width chars
    $normalized = @()
    foreach ($t in $tokens) {
        $n = $t.Trim([char]0xFEFF, [char]0x200B, [char]0x200C, [char]0x200D, "`r", "`n", "`t", " ")
        if ($n.Length -gt 0) { $normalized += $n }
    }
    Write-Log "Normalized to $($normalized.Count) tokens."

    $garbledList = @()
    for ($i = 0; $i -lt $normalized.Count; $i++) {
        $t = $normalized[$i]

        # Case 1: standalone noise token -> next token is garbled
        if ($t -match '^(?i)(c|20|c20|20c)$') {
            if ($i + 1 -lt $normalized.Count) {
                $next = $normalized[$i + 1]
                if ($next -notmatch '^(?i)(c|20|c20|20c)$' -and
                    $next.Length -ge $MinLength -and
                    $next -match '[^\x00-\x7F]') {
                    $garbledList += $next
                }
            }
        }
        # Case 2: noise prefix attached to garbled text
        elseif ($t -match '^(?i)(c?20|20c)(.+)$') {
            $rest = $Matches[2]
            if ($rest.Length -ge $MinLength -and $rest -match '[^\x00-\x7F]') {
                $garbledList += $rest
            }
        }
    }

    # Fallback: if nothing matched via 20/c pattern, take ALL non-ASCII tokens
    if ($garbledList.Count -eq 0) {
        Write-Log "No matches via 20/c pattern. Falling back to all non-ASCII tokens." "WARN"
        foreach ($t in $normalized) {
            if ($t.Length -ge $MinLength -and $t -match '[^\x00-\x7F]' -and
                $t -notmatch '^(?i)(c|20|c20|20c)$') {
                $garbledList += $t
            }
        }
    }

    $garbledList = $garbledList | Select-Object -Unique
    Write-Log "Found $($garbledList.Count) unique garbled string(s)."

    # Dump extracted strings for debugging
    $dumpPath = Join-Path (Split-Path -Parent $LogFile) "garbled_dump.txt"
    try {
        $dumpLines = @("=== Garbled strings extracted ===")
        $di = 0
        foreach ($g in $garbledList) {
            $di++
            $codes = ($g.ToCharArray() | ForEach-Object { "U+{0:X4}" -f [int]$_ }) -join " "
            $dumpLines += "[$di] len=$($g.Length) text=$g"
            $dumpLines += "     codes: $codes"
        }
        $dumpLines | Set-Content -Path $dumpPath -Encoding UTF8
        Write-Log "Dumped extracted strings to: $dumpPath"
    } catch {
        Write-Log "Failed to dump garbled strings: $($_.Exception.Message)" "WARN"
    }

    if ($garbledList.Count -eq 0) {
        Write-Log "No garbled strings found. Check the input file format." "WARN"
        return
    }

    if ($MaxGarbled -gt 0 -and $garbledList.Count -gt $MaxGarbled) {
        Write-Log "Limiting to first $MaxGarbled garbled string(s)." "WARN"
        $garbledList = $garbledList | Select-Object -First $MaxGarbled
    }

    Write-Host ""
    Write-Host "Found $($garbledList.Count) unique garbled string(s):" -ForegroundColor Cyan
    $i = 0
    foreach ($g in $garbledList) {
        $i++
        Write-Host "  [$i] $g" -ForegroundColor Yellow
    }
    Write-Host ""

    # ------------------------------------------------------------
    # Helper: score decoded text by readability
    # ------------------------------------------------------------
    function Get-Score {
        param([string]$Text)
        if ([string]::IsNullOrWhiteSpace($Text)) { return -1 }
        $hangul    = ([regex]::Matches($Text, '[\uAC00-\uD7A3]')).Count
        $ascii     = ([regex]::Matches($Text, '[a-zA-Z0-9\s]')).Count
        $printable = ([regex]::Matches($Text, '[\u0020-\u007E\uAC00-\uD7A3]')).Count
        $bad       = ([regex]::Matches($Text, '[\uFFFD\u0000-\u001F]')).Count
        return ($hangul * 10) + ($ascii * 2) + $printable - ($bad * 20)
    }

    # ------------------------------------------------------------
    # Helper: translate text to target language
    # ------------------------------------------------------------
    function Translate-Text {
        param([string]$Text, [string]$TargetLang)
        if ([string]::IsNullOrWhiteSpace($Text)) { return "" }
        try {
            $q = [uri]::EscapeDataString($Text)
            $url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=$TargetLang&dt=t&q=$q"
            $resp = Invoke-RestMethod -Uri $url -Method Get -TimeoutSec 15 `
                -Headers @{ "User-Agent" = "Mozilla/5.0" }
            $translated = ""
            foreach ($seg in $resp[0]) {
                if ($seg -and $seg[0]) { $translated += $seg[0] }
            }
            if ([string]::IsNullOrWhiteSpace($translated)) { return "" }
            return $translated
        } catch {
            return ""
        }
    }

    # ------------------------------------------------------------
    # World language list
    # ------------------------------------------------------------
    $languages = @(
        @{ Code = 'en';    Name = 'English' },
        @{ Code = 'ko';    Name = 'Korean' },
        @{ Code = 'ja';    Name = 'Japanese' },
        @{ Code = 'zh-CN'; Name = 'Chinese (Simplified)' },
        @{ Code = 'zh-TW'; Name = 'Chinese (Traditional)' },
        @{ Code = 'es';    Name = 'Spanish' },
        @{ Code = 'fr';    Name = 'French' },
        @{ Code = 'de';    Name = 'German' },
        @{ Code = 'ru';    Name = 'Russian' },
        @{ Code = 'ar';    Name = 'Arabic' },
        @{ Code = 'pt';    Name = 'Portuguese' },
        @{ Code = 'it';    Name = 'Italian' },
        @{ Code = 'vi';    Name = 'Vietnamese' },
        @{ Code = 'th';    Name = 'Thai' },
        @{ Code = 'id';    Name = 'Indonesian' },
        @{ Code = 'hi';    Name = 'Hindi' },
        @{ Code = 'tr';    Name = 'Turkish' },
        @{ Code = 'nl';    Name = 'Dutch' },
        @{ Code = 'pl';    Name = 'Polish' },
        @{ Code = 'sv';    Name = 'Swedish' },
        @{ Code = 'uk';    Name = 'Ukrainian' },
        @{ Code = 'cs';    Name = 'Czech' },
        @{ Code = 'el';    Name = 'Greek' },
        @{ Code = 'he';    Name = 'Hebrew' },
        @{ Code = 'fa';    Name = 'Persian' },
        @{ Code = 'ms';    Name = 'Malay' },
        @{ Code = 'tl';    Name = 'Filipino' },
        @{ Code = 'da';    Name = 'Danish' },
        @{ Code = 'fi';    Name = 'Finnish' },
        @{ Code = 'no';    Name = 'Norwegian' },
        @{ Code = 'hu';    Name = 'Hungarian' },
        @{ Code = 'ro';    Name = 'Romanian' },
        @{ Code = 'bg';    Name = 'Bulgarian' },
        @{ Code = 'hr';    Name = 'Croatian' },
        @{ Code = 'sk';    Name = 'Slovak' },
        @{ Code = 'sr';    Name = 'Serbian' },
        @{ Code = 'sl';    Name = 'Slovenian' },
        @{ Code = 'lt';    Name = 'Lithuanian' },
        @{ Code = 'lv';    Name = 'Latvian' },
        @{ Code = 'et';    Name = 'Estonian' },
        @{ Code = 'ca';    Name = 'Catalan' },
        @{ Code = 'gl';    Name = 'Galician' },
        @{ Code = 'eu';    Name = 'Basque' },
        @{ Code = 'is';    Name = 'Icelandic' },
        @{ Code = 'ga';    Name = 'Irish' },
        @{ Code = 'cy';    Name = 'Welsh' },
        @{ Code = 'sq';    Name = 'Albanian' },
        @{ Code = 'mk';    Name = 'Macedonian' },
        @{ Code = 'bn';    Name = 'Bengali' },
        @{ Code = 'ta';    Name = 'Tamil' },
        @{ Code = 'te';    Name = 'Telugu' },
        @{ Code = 'ur';    Name = 'Urdu' },
        @{ Code = 'ne';    Name = 'Nepali' },
        @{ Code = 'si';    Name = 'Sinhala' },
        @{ Code = 'km';    Name = 'Khmer' },
        @{ Code = 'lo';    Name = 'Lao' },
        @{ Code = 'my';    Name = 'Burmese' },
        @{ Code = 'mn';    Name = 'Mongolian' },
        @{ Code = 'ka';    Name = 'Georgian' },
        @{ Code = 'az';    Name = 'Azerbaijani' },
        @{ Code = 'kk';    Name = 'Kazakh' },
        @{ Code = 'uz';    Name = 'Uzbek' },
        @{ Code = 'af';    Name = 'Afrikaans' },
        @{ Code = 'sw';    Name = 'Swahili' },
        @{ Code = 'am';    Name = 'Amharic' },
        @{ Code = 'yo';    Name = 'Yoruba' },
        @{ Code = 'zu';    Name = 'Zulu' },
        @{ Code = 'ha';    Name = 'Hausa' },
        @{ Code = 'ig';    Name = 'Igbo' },
        @{ Code = 'so';    Name = 'Somali' }
    )

    $encodings = @(
        'unicode', 'utf-8', 'utf-16', 'utf-16BE', 'utf-32', 'utf-32BE',
        'euc-kr', 'gbk', 'shift_jis', 'windows-1252', 'iso-8859-1'
    )

    # ------------------------------------------------------------
    # Decode a single garbled string
    # ------------------------------------------------------------
    function Get-DecodedCandidates {
        param([string]$Garbled, [int]$TopN = 3)
        $results = @()

        foreach ($encA in $encodings) {
            try {
                $bytes = [System.Text.Encoding]::GetEncoding($encA).GetBytes($Garbled)
            } catch { continue }

            foreach ($encB in $encodings) {
                try {
                    $decoded = [System.Text.Encoding]::GetEncoding($encB).GetString($bytes)
                } catch { continue }

                $score = Get-Score $decoded
                if ($score -gt 0) {
                    $results += [PSCustomObject]@{
                        Method = "Encode $encA -> Decode $encB"
                        Score  = $score
                        Text   = $decoded
                    }
                }

                $revBytes = $bytes.Clone()
                [Array]::Reverse($revBytes)
                try {
                    $decodedRev = [System.Text.Encoding]::GetEncoding($encB).GetString($revBytes)
                    $scoreRev = Get-Score $decodedRev
                    if ($scoreRev -gt 0) {
                        $results += [PSCustomObject]@{
                            Method = "Encode $encA -> Reverse -> Decode $encB"
                            Score  = $scoreRev
                            Text   = $decodedRev
                        }
                    }
                } catch {}
            }
        }

        $bytesLE = [System.Text.Encoding]::Unicode.GetBytes($Garbled)
        for ($key = 0; $key -lt 256; $key++) {
            $xored = [byte[]]::new($bytesLE.Length)
            for ($i = 0; $i -lt $bytesLE.Length; $i++) {
                $xored[$i] = $bytesLE[$i] -bxor $key
            }
            foreach ($enc in @('utf-8', 'euc-kr', 'gbk')) {
                try {
                    $decoded = [System.Text.Encoding]::GetEncoding($enc).GetString($xored)
                    $score = Get-Score $decoded
                    if ($score -gt 20) {
                        $results += [PSCustomObject]@{
                            Method = ("UTF-16LE bytes XOR 0x{0:X2} -> Decode {1}" -f $key, $enc)
                            Score  = $score
                            Text   = $decoded
                        }
                    }
                } catch {}
            }
        }

        for ($shift = -1000; $shift -le 1000; $shift++) {
            $shifted = -join ($Garbled.ToCharArray() | ForEach-Object {
                $newCode = [int]$_ + $shift
                if ($newCode -ge 0 -and $newCode -le 0xFFFF) { [char]$newCode } else { $_ }
            })
            $score = Get-Score $shifted
            if ($score -gt 20) {
                $results += [PSCustomObject]@{
                    Method = "Caesar shift $shift"
                    Score  = $score
                    Text   = $shifted
                }
            }
        }

        return $results | Sort-Object Score -Descending | Select-Object -First $TopN
    }

    # ------------------------------------------------------------
    # Main loop
    # ------------------------------------------------------------
    $allRows = New-Object System.Collections.Generic.List[object]
    $seen    = New-Object System.Collections.Generic.HashSet[string]

    $gIdx = 0
    foreach ($garbled in $garbledList) {
        $gIdx++
        Write-Log "Processing [$gIdx/$($garbledList.Count)]: $garbled"

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $top = Get-DecodedCandidates -Garbled $garbled -TopN $TopN
        $sw.Stop()
        Write-Log ("Decoding took {0:N1}s, found {1} candidate(s)." -f $sw.Elapsed.TotalSeconds, $top.Count)

        if ($top.Count -eq 0) { continue }

        $cIdx = 0
        foreach ($r in $top) {
            $cIdx++
            Write-Host ("=" * 70) -ForegroundColor DarkCyan
            Write-Host "[$gIdx.$cIdx] Method : $($r.Method)" -ForegroundColor Cyan
            Write-Host "[$gIdx.$cIdx] Score  : $($r.Score)" -ForegroundColor Cyan
            Write-Host "[$gIdx.$cIdx] Text   : $($r.Text)" -ForegroundColor Yellow
            Write-Host ("-" * 70) -ForegroundColor DarkCyan

            if ($SkipTranslation) { continue }

            foreach ($lang in $languages) {
                $translated = Translate-Text -Text $r.Text -TargetLang $lang.Code
                Start-Sleep -Milliseconds $DelayMs

                if ([string]::IsNullOrWhiteSpace($translated)) { continue }
                $trimmed = $translated.Trim()
                if ($trimmed.Length -lt 2) { continue }
                if ($trimmed -match '^[\?\s\p{P}]+$') { continue }

                $key = "$($lang.Name)|$trimmed"
                if ($seen.Add($key)) {
                    $allRows.Add([PSCustomObject]@{
                        Country = $lang.Name
                        Code    = $lang.Code
                        Keyword = $trimmed
                        Source  = $r.Text
                        Method  = $r.Method
                        Score   = $r.Score
                    })
                    Write-Host ("  [{0,-22}] {1}" -f $lang.Name, $trimmed) -ForegroundColor Green
                }
            }
            Write-Host ""
        }
    }

    # ------------------------------------------------------------
    # Save results
    # ------------------------------------------------------------
    if ($allRows.Count -eq 0) {
        Write-Log "No valid translations collected. Nothing to save." "WARN"
        return
    }

    $outDir = Split-Path -Parent $OutputFile
    if ($outDir -and -not (Test-Path $outDir)) {
        Write-Log "Creating output directory: $outDir"
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }

    $sorted = $allRows | Sort-Object Country, Keyword
    $sorted | Export-Csv -Path $OutputFile -NoTypeInformation -Encoding $OutputEncoding

    Write-Log "Saved $($sorted.Count) unique row(s) to: $OutputFile"

    Write-Host ""
    Write-Host "Summary by country:" -ForegroundColor Cyan
    $sorted | Group-Object Country | Sort-Object Name | ForEach-Object {
        Write-Host ("  {0,-22} : {1}" -f $_.Name, $_.Count) -ForegroundColor Green
    }

} catch {
    Write-Log "FATAL: $($_.Exception.Message)" "ERROR"
    Write-Log "Stack: $($_.ScriptStackTrace)" "ERROR"
    Write-Host ""
    Write-Host "Error occurred. Check the log file:" -ForegroundColor Red
    Write-Host "  $LogFile" -ForegroundColor Yellow
}
finally {
    Write-Host ""
    Write-Host "Script finished. Press any key to close this window..." -ForegroundColor Cyan
    if ($Host.Name -eq 'ConsoleHost') {
        try { [void][System.Console]::ReadKey($true) } catch {}
    }
}