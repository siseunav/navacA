# ============================================================
# NAVac MIK INBOUND IP BLOCK
# VERSION 1.1
# ============================================================
# 1. PATH CONFIGURATION
# ============================================================
$BaseDir = "F:\beuta"
$CsvFile = Join-Path $BaseDir "blocked_ip_list.csv"
$RetryFile = Join-Path $BaseDir "blocked_ip_retry.csv"
$LogDir = Join-Path $BaseDir "logs"
$LogFile = Join-Path $LogDir "NAVac_IP_Block.log"
$RulePrefix = "NAVac_MIK_IP_BLOCK_"
# ============================================================
# 2. INITIALIZATION
# ============================================================

New-Item -ItemType Directory -Path $LogDir -Force |
    Out-Null

$LogLines = New-Object System.Collections.Generic.List[string]

$LogLines.Add("NAVac MIK INBOUND IP BLOCK")
$LogLines.Add("VERSION: 1.1")
$LogLines.Add("DATE: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")

if (!(Test-Path -LiteralPath $InputFile -PathType Leaf)) {

    Write-Host "[ERROR] INPUT FILE NOT FOUND"
    Write-Host $InputFile

    exit 1
}

Write-Host ""
Write-Host "=============================================="
Write-Host "       NAVac MIK INBOUND IP BLOCK"
Write-Host "=============================================="

# ============================================================
# 3. LOAD PREVIOUS FAILED IP
# ============================================================

Write-Host "[RETRY] Loading previous failed IP addresses..."

$IPList = New-Object System.Collections.Generic.List[string]

if (Test-Path -LiteralPath $RetryFile -PathType Leaf) {

    try {

        $PreviousFailures = Import-Csv -LiteralPath $RetryFile

        foreach ($Entry in $PreviousFailures) {

            $IP = [string]$Entry.IPAddress

            $ParsedIP = $null

            if (
                $IP -match '^\d{1,3}(\.\d{1,3}){3}$' -and
                [System.Net.IPAddress]::TryParse(
                    $IP,
                    [ref]$ParsedIP
                ) -and
                $ParsedIP.AddressFamily -eq
                [System.Net.Sockets.AddressFamily]::InterNetwork
            ) {

                $IP = $ParsedIP.ToString()

                if (!$IPList.Contains($IP)) {
                    $IPList.Add($IP)
                }
            }
        }

        Write-Host "[RETRY] PREVIOUS FAILED: $($IPList.Count)"

    }
    catch {

        Write-Host "[WARNING] RETRY FILE READ FAILED"
        Write-Host $_.Exception.Message
    }
}

# ============================================================
# 4. READ NEW INPUT
# ============================================================

Write-Host "[READ] Loading source log..."

$Content = [System.IO.File]::ReadAllText($InputFile)

# ============================================================
# 5. EXTRACT NEW IPv4
# ============================================================

Write-Host "[SCAN] Extracting IPv4 addresses..."

$Pattern = '(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])'

$Matches = [regex]::Matches($Content, $Pattern)

$NewCount = 0

foreach ($Match in $Matches) {

    $IP = $Match.Value
    $ParsedIP = $null

    if ([System.Net.IPAddress]::TryParse(
        $IP,
        [ref]$ParsedIP
    )) {

        if (
            $ParsedIP.AddressFamily -eq
            [System.Net.Sockets.AddressFamily]::InterNetwork
        ) {

            $Bytes = $ParsedIP.GetAddressBytes()

            $IsValidTarget = $true

            # Exclude unspecified and loopback
            if ($Bytes[0] -eq 0 -or $Bytes[0] -eq 127) {
                $IsValidTarget = $false
            }

            # Exclude link-local
            if ($Bytes[0] -eq 169 -and $Bytes[1] -eq 254) {
                $IsValidTarget = $false
            }

            # Exclude multicast and reserved ranges
            if ($Bytes[0] -ge 224) {
                $IsValidTarget = $false
            }

            if ($IsValidTarget) {

                $IP = $ParsedIP.ToString()

                if (!$IPList.Contains($IP)) {

                    $IPList.Add($IP)
                    $NewCount++
                }
            }
        }
    }
}

Write-Host "[NEW] NEW IP ADDRESSES: $NewCount"
Write-Host "[TOTAL] IP TO PROCESS: $($IPList.Count)"

# ============================================================
# 6. PROCESS INDIVIDUAL INBOUND IP BLOCK
# ============================================================

$Results = New-Object System.Collections.Generic.List[object]

$RetryResults = New-Object System.Collections.Generic.List[object]

$Blocked = 0
$Failed = 0
$Index = 0

foreach ($IP in $IPList) {

    $Index++

    $RuleName = $RulePrefix + $IP.Replace(".", "_")

    Write-Host ""
    Write-Host "[$Index/$($IPList.Count)] IP: $IP"

    $Status = "FAILED"
    $ErrorMessage = ""

    try {

        $ExistingRule = Get-NetFirewallRule `
            -Name $RuleName `
            -ErrorAction SilentlyContinue

        if ($null -ne $ExistingRule) {

            Set-NetFirewallRule `
                -Name $RuleName `
                -Enabled True `
                -ErrorAction Stop

        }
        else {

            New-NetFirewallRule `
                -Name $RuleName `
                -DisplayName "NAVac MIK Block $IP" `
                -Description "NAVac MIK individual inbound IPv4 block" `
                -Direction Inbound `
                -Action Block `
                -RemoteAddress $IP `
                -Protocol Any `
                -Profile Any `
                -Enabled True `
                -ErrorAction Stop |
                Out-Null
        }

        # VERIFY RULE

        $Verify = Get-NetFirewallRule `
            -Name $RuleName `
            -ErrorAction Stop

        if (
            [string]$Verify.Enabled -eq "True" -and
            [string]$Verify.Direction -eq "Inbound" -and
            [string]$Verify.Action -eq "Block"
        ) {

            $Status = "BLOCKED"
            $Blocked++

            Write-Host "[PASS] BLOCK RULE VERIFIED"

        }
        else {

            $Status = "VERIFY_FAILED"

            Write-Host "[FAIL] VERIFICATION FAILED"
        }

    }
    catch {

        $Status = "FAILED"
        $ErrorMessage = $_.Exception.Message

        Write-Host "[ERROR] $ErrorMessage"
    }

    # ========================================================
    # SAVE RESULT
    # ========================================================

    $Results.Add(
        [PSCustomObject]@{
            IPAddress = $IP
            Direction = "Inbound"
            Action = "Block"
            Status = $Status
            RuleName = $RuleName
            Date = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
            Error = $ErrorMessage
        }
    )

    # ========================================================
    # KEEP FAILED IP FOR NEXT EXECUTION
    # ========================================================

    if ($Status -ne "BLOCKED") {

        $Failed++

        $RetryResults.Add(
            [PSCustomObject]@{
                IPAddress = $IP
                Status = $Status
                RetryDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                Error = $ErrorMessage
            }
        )

        Write-Host "[RETRY QUEUE] SAVED FOR NEXT EXECUTION"

    }
}

# ============================================================
# 7. SAVE MAIN CSV
# ============================================================

Write-Host ""
Write-Host "[SAVE] Writing main IP report..."

$Results |
    Export-Csv `
        -LiteralPath $CsvFile `
        -NoTypeInformation `
        -Encoding Unicode

# ============================================================
# 8. SAVE FAILED IP RETRY LIST
# ============================================================

Write-Host "[SAVE] Updating retry list..."

if ($RetryResults.Count -gt 0) {

    $RetryResults |
        Export-Csv `
            -LiteralPath $RetryFile `
            -NoTypeInformation `
            -Encoding Unicode

}
else {

    if (Test-Path -LiteralPath $RetryFile) {

        Remove-Item -LiteralPath $RetryFile -Force
    }

    Write-Host "[PASS] NO FAILED IP REMAINING"
}

# ============================================================
# 9. SAVE LOG
# ============================================================

$LogLines.Add("==============================================")
$LogLines.Add("NEW IP: $NewCount")
$LogLines.Add("TOTAL: $($IPList.Count)")
$LogLines.Add("BLOCKED: $Blocked")
$LogLines.Add("FAILED: $Failed")
$LogLines.Add("RETRY FILE: $RetryFile")
$LogLines.Add("CSV: $CsvFile")
$LogLines.Add("END: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")

[System.IO.File]::AppendAllLines(
    $LogFile,
    [string[]]$LogLines.ToArray(),
    [System.Text.Encoding]::Unicode
)

# ============================================================
# 10. FINAL RESULT
# ============================================================

Write-Host ""
Write-Host "=============================================="
Write-Host "              FINAL RESULT"
Write-Host "=============================================="

Write-Host "[TOTAL] $($IPList.Count)"
Write-Host "[BLOCKED] $Blocked"
Write-Host "[FAILED] $Failed"

Write-Host ""
Write-Host "[CSV] $CsvFile"
Write-Host "[RETRY] $RetryFile"
Write-Host "[LOG] $LogFile"

Write-Host ""
Write-Host "[INBOUND] INDIVIDUAL IP BLOCK"
Write-Host "[OUTBOUND] NOT MODIFIED"
Write-Host "[PROFILE POLICY] NOT MODIFIED"
Write-Host "[FAILED IP] PRESERVED FOR NEXT RUN"

Write-Host ""
Write-Host "The-END"

Read-Host "Press ENTER to close"
