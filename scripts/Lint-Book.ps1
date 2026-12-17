<#
.SYNOPSIS
    Deterministic quality gate for Novels book directories (Windows PowerShell 5.1).
.DESCRIPTION
    Checks manuscript chapters (manuscript\ch-*.md) and optionally canon files
    (bible\, characters\, outline\) for:
      - Word counts & H1 chapter headings
      - Hard rule violations: Earth anachronisms, currency, imperial units
      - Prose craft advisory: filter-verb crutches ("I saw", "I heard", etc.)
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\Lint-Book.ps1 -BookDir .\book-06
    powershell -ExecutionPolicy Bypass -File .\scripts\Lint-Book.ps1 -BookDir .\book-07 -IncludeCanon
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$BookDir,

    [switch]$IncludeCanon,

    [int]$MinChapterWords = 0
)

$ErrorActionPreference = 'Stop'

$resolvedBook = (Resolve-Path -Path $BookDir).Path
if (-not (Test-Path -Path $resolvedBook -PathType Container)) {
    Write-Error "Book directory not found: $BookDir"
    exit 1
}

$manuscriptDir = Join-Path $resolvedBook 'manuscript'
$chapters = @()
if (Test-Path -Path $manuscriptDir) {
    $chapters = Get-ChildItem -Path $manuscriptDir -Filter 'ch-*.md' -File | Sort-Object Name
}

Write-Host "=== Lint-Book: $(Split-Path $resolvedBook -Leaf) ===" -ForegroundColor Cyan

$hardErrors = New-Object System.Collections.Generic.List[string]
$totalWords = 0
$craftRows = @()

if ($chapters.Count -eq 0) {
    Write-Host "No drafted chapters (manuscript\ch-*.md) found yet." -ForegroundColor Yellow
} else {
    Write-Host "`n[Manuscript Word Counts]" -ForegroundColor White
    foreach ($ch in $chapters) {
        $raw = Get-Content -Path $ch.FullName -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) {
            $hardErrors.Add("$($ch.Name): File is empty.")
            continue
        }

        $lines = Get-Content -Path $ch.FullName -Encoding UTF8
        $firstHeading = $lines | Where-Object { $_ -match '^#\s+.+' } | Select-Object -First 1
        if (-not $firstHeading) {
            $hardErrors.Add("$($ch.Name): Missing top-level '# ' chapter heading.")
        }

        $words = ([regex]::Matches($raw, '\b\S+\b')).Count
        $totalWords += $words

        if ($MinChapterWords -gt 0 -and $words -lt $MinChapterWords) {
            $hardErrors.Add("$($ch.Name): Below minimum word count ($words < $MinChapterWords).")
        }

        $filterMatches = ([regex]::Matches($raw, '\bI\s+(saw|heard|felt|noticed|realized)\b', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)).Count
        $craftRows += [PSCustomObject]@{
            Chapter     = $ch.Name
            Words       = $words
            FilterVerbs = $filterMatches
        }

        Write-Host ("  {0,-12} {1,6} words  (filter verbs: {2})" -f $ch.Name, $words, $filterMatches)
    }
    Write-Host ("  {0,-12} {1,6} words" -f 'TOTAL', $totalWords) -ForegroundColor Green
}

# Collect files to scan for hard rule violations
$filesToScan = New-Object System.Collections.Generic.List[System.IO.FileInfo]
foreach ($ch in $chapters) { $filesToScan.Add($ch) }

if ($IncludeCanon) {
    foreach ($sub in @('bible', 'characters', 'outline')) {
        $subPath = Join-Path $resolvedBook $sub
        if (Test-Path -Path $subPath) {
            $mdFiles = Get-ChildItem -Path $subPath -Filter '*.md' -File | Sort-Object Name
            foreach ($f in $mdFiles) { $filesToScan.Add($f) }
        }
    }
}

$anachronismPattern = '(?i)(\bduct\s+tape\b|\bdollars?\b|\$[0-9]+|\b(NASA|FBI|CIA|Google|Amazon|iPhone|Twitter|TikTok)\b)'
$imperialPattern    = '(?i)\b\d+(\.\d+)?\s*(feet|foot|ft|inches|inch|pounds|lbs?|miles?|fahrenheit|°F)\b'

Write-Host "`n[Hard Rule Scan: Anachronisms, Currency & Imperial Units]" -ForegroundColor White

foreach ($file in $filesToScan) {
    $lines = Get-Content -Path $file.FullName -Encoding UTF8
    $relName = $file.FullName.Substring($resolvedBook.Length).TrimStart('\', '/')
    $isWorldRules = ($file.Name -eq 'world-rules.md')

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $lineNum = $i + 1

        # Exempt the canonical rule-definition line in world-rules.md
        if ($isWorldRules -and $line -match '^\-\s+\*\*Units\s*&\s*Currency:\*\*') {
            continue
        }

        if ($line -match $anachronismPattern) {
            $hardErrors.Add("${relName}:${lineNum}: Anachronism/currency match -> $($matches[0])")
        }

        if ($line -match $imperialPattern) {
            # Exempt grandfathered Book 1 Helios-Zero references
            if ($line -match '(?i)(two miles wide|twenty-foot)') {
                continue
            }
            $hardErrors.Add("${relName}:${lineNum}: Imperial unit match -> $($matches[0])")
        }
    }
}

if ($hardErrors.Count -eq 0) {
    Write-Host "  PASS: 0 hard rule violations across $($filesToScan.Count) file(s)." -ForegroundColor Green
    exit 0
} else {
    Write-Host "  FAIL: $($hardErrors.Count) hard rule violation(s) found:" -ForegroundColor Red
    foreach ($err in $hardErrors) {
        Write-Host "    - $err" -ForegroundColor Red
    }
    exit 1
}
