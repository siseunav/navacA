
# ============================================================
# POWERSHELL 5.1
# POWER SHELL CONSOLE LOGGER
#
# LOG:
#   1. Transcript
#   2. Error
#   3. Command
#   4. PSReadLine History
#
# ENCODING:
#   B = UTF-8 BOM
#   U = UTF-8 NO BOM
#
# ============================================================

$ErrorActionPreference = "Continue"

# ------------------------------------------------------------
# 0. UTF-8 CONSOLE
# ------------------------------------------------------------

try {
    & "$env:SystemRoot\System32\chcp.com" 65001 | Out-Null

    [Console]::InputEncoding =
        New-Object System.Text.UTF8Encoding($false)

    [Console]::OutputEncoding =
        New-Object System.Text.UTF8Encoding($false)

    $OutputEncoding =
        New-Object System.Text.UTF8Encoding($false)
}
catch {
    Write-Host "Console encoding error: $($_.Exception.Message)"
}

# ------------------------------------------------------------
# 1. SAVE DIRECTORY
# ------------------------------------------------------------

$SaveDir = "F:\codie\shiny"

Write-Host "Creating save directory..."

if (!(Test-Path -LiteralPath $SaveDir)) {
    New-Item `
        -ItemType Directory `
        -Path $SaveDir `
        -Force | Out-Null
}

# ------------------------------------------------------------
# 2. FILE NAMES
# ------------------------------------------------------------

$Ts = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"

$TranscriptFile = Join-Path $SaveDir "shiny-sun_$Ts.out"
$ErrorLog       = Join-Path $SaveDir "Error_$Ts.log"
$CmdLog         = Join-Path $SaveDir "Command_$Ts.log"
$HistLog        = Join-Path $SaveDir "History_$Ts.log"

# ------------------------------------------------------------
# 3. ENCODING SELECTION
# ------------------------------------------------------------

Write-Host ""
Write-Host "===================================="
Write-Host " PowerShell Console Logger"
Write-Host "===================================="
Write-Host ""
Write-Host "[B] UTF-8 BOM"
Write-Host "[U] UTF-8 No BOM"
Write-Host "Enter = UTF-8 BOM"
Write-Host ""

do {
    $answer = (Read-Host "Select B/U").Trim().ToUpper()

    switch ($answer) {
        "" {
            $UseNoBom = $false
            $ok = $true
        }

        "B" {
            $UseNoBom = $false
            $ok = $true
        }

        "U" {
            $UseNoBom = $true
            $ok = $true
        }

        default {
            Write-Host "Enter B, U or Enter."
            $ok = $false
        }
    }
}
until ($ok)

# ------------------------------------------------------------
# 4. ENCODING OBJECT
# ------------------------------------------------------------

if ($UseNoBom) {
    $script:LogEncoding =
        New-Object System.Text.UTF8Encoding($false)
}
else {
    $script:LogEncoding =
        New-Object System.Text.UTF8Encoding($true)
}

# ------------------------------------------------------------
# 5. UNIFIED FILE APPEND
# ------------------------------------------------------------

function Add-LogText {

    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [AllowEmptyString()]
        [string]$Text
    )

    try {
        $data = $Text + [Environment]::NewLine

        [System.IO.File]::AppendAllText(
            $Path,
            $data,
            $script:LogEncoding
        )
    }
    catch {
        Write-Host "Log write error: $($_.Exception.Message)"
    }
}

# ------------------------------------------------------------
# 6. ERROR LOG
# ------------------------------------------------------------

function Save-ErrorLog {

    param(
        [object]$ErrorRecord
    )

    try {
        $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"

        Add-LogText $ErrorLog "========================================"
        Add-LogText $ErrorLog "TIME : $Time"
        Add-LogText $ErrorLog "ERROR:"
        Add-LogText $ErrorLog ($ErrorRecord | Out-String)
    }
    catch {}
}

# ------------------------------------------------------------
# 7. COMMAND LOG
# ------------------------------------------------------------

function Save-CmdLog {

    param(
        [string]$Cmd
    )

    $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"

    Add-LogText $CmdLog "[$Time] PS> $Cmd"
}

# ------------------------------------------------------------
# 8. INITIAL INFORMATION
# ------------------------------------------------------------

Write-Host ""
Write-Host "===================================="
Write-Host " Power_Shell_Console_Logger"
Write-Host "===================================="
Write-Host "Time       : $(Get-Date)"
Write-Host "Transcript : $TranscriptFile"
Write-Host "Error      : $ErrorLog"
Write-Host "Command    : $CmdLog"
Write-Host "History    : $HistLog"
Write-Host "Encoding   : $(if ($UseNoBom) {'UTF-8 No BOM'} else {'UTF-8 BOM'})"
Write-Host ""

# ------------------------------------------------------------
# 9. PSREADLINE INFORMATION
# ------------------------------------------------------------

$HistoryPath = $null

try {

    $PSReadLineModule = Get-Module PSReadLine

    if ($PSReadLineModule) {
        Add-LogText $ErrorLog `
            "PSReadLine Version : $($PSReadLineModule.Version)"
    }

    $HistoryPath = (Get-PSReadLineOption).HistorySavePath

    Add-LogText $HistLog "HistorySavePath : $HistoryPath"
}
catch {
    Save-ErrorLog $_
}

# ------------------------------------------------------------
# 10. START TRANSCRIPT
# ------------------------------------------------------------

$TranscriptStarted = $false

try {

    Start-Transcript `
        -Path $TranscriptFile `
        -Append `
        -Force `
        -ErrorAction Stop

    $TranscriptStarted = $true
}
catch {
    Write-Host "Transcript error: $($_.Exception.Message)"
    Save-ErrorLog $_
}

# ------------------------------------------------------------
# 11. COMMAND LOOP
# ------------------------------------------------------------

Write-Host ""
Write-Host "Logger started."
Write-Host "Type exit to finish."
Write-Host ""

try {

    while ($true) {

        $cmd = $null

        try {
            $cmd = Read-Host "PS"
        }
        catch {
            Save-ErrorLog $_
            continue
        }

        if ([string]::IsNullOrWhiteSpace($cmd)) {
            continue
        }

        # Save command
        Save-CmdLog $cmd

        # Exit
        if ($cmd.Trim() -match '^(?i:exit)$') {
            break
        }

        # Execute command
        try {

            $global:LASTEXITCODE = $null

            $ExecutionErrors = @()

            Invoke-Expression $cmd `
                2>&1 `
                -ErrorVariable +ExecutionErrors |
                Out-Host

            foreach ($ExecutionError in $ExecutionErrors) {
                Save-ErrorLog $ExecutionError
            }

        }
        catch {

            Save-ErrorLog $_

            Write-Host ""
            Write-Host "Command execution error:"
            Write-Host $_.Exception.Message
        }
    }
}
catch {

    Save-ErrorLog $_

    Write-Host "Whole loop error:"
    Write-Host $_.Exception.Message
}

# ------------------------------------------------------------
# 12. FINALIZE
# ------------------------------------------------------------

finally {

    Write-Host ""
    Write-Host "Finalizing logs..."

    # Stop transcript
    if ($TranscriptStarted) {

        try {
            Stop-Transcript | Out-Null
        }
        catch {
            Save-ErrorLog $_
        }
    }

    # Copy PSReadLine history
    try {

        if (
            $HistoryPath -and
            (Test-Path -LiteralPath $HistoryPath)
        ) {

            Copy-Item `
                -LiteralPath $HistoryPath `
                -Destination $HistLog `
                -Force `
                -ErrorAction Stop

        }
    }
    catch {
        Save-ErrorLog $_
    }

    # --------------------------------------------------------
    # 13. ENCODING NORMALIZATION
    # --------------------------------------------------------

    if ($UseNoBom) {

        $utf8NoBom =
            New-Object System.Text.UTF8Encoding($false)

        $LogFiles = @(
            $TranscriptFile,
            $ErrorLog,
            $CmdLog,
            $HistLog
        )

        foreach ($LogFile in $LogFiles) {

            try {

                if (Test-Path -LiteralPath $LogFile) {

                    $Content =
                        [System.IO.File]::ReadAllText($LogFile)

                    [System.IO.File]::WriteAllText(
                        $LogFile,
                        $Content,
                        $utf8NoBom
                    )
                }
            }
            catch {
                Write-Host "Encoding conversion error: $LogFile"
                Write-Host $_.Exception.Message
            }
        }

        Write-Host "Encoding: UTF-8 No BOM"
    }
    else {
        Write-Host "Encoding: UTF-8 BOM"
    }

    # --------------------------------------------------------
    # 14. FINAL INFORMATION
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "===================================="
    Write-Host " LOGGER FINISHED"
    Write-Host "===================================="

    Write-Host "Transcript : $TranscriptFile"
    Write-Host "Error      : $ErrorLog"
    Write-Host "Command    : $CmdLog"
    Write-Host "History    : $HistLog"

    Write-Host ""
    Write-Host "Completed."
}
