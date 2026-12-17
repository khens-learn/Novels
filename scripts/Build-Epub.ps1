<#
.SYNOPSIS
    Builds an EPUB 3.0 file from a Novels book directory using native .NET compression (Windows PowerShell 5.1).
.DESCRIPTION
    Packages manuscript\ch-*.md (plus cover.png if present) into a valid EPUB archive with:
      - Uncompressed UTF-8 (no BOM) mimetype as the first entry
      - META-INF/container.xml
      - OEBPS/content.opf, toc.ncx, nav.xhtml, style.css, cover.xhtml, and ch-XX.xhtml
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\Build-Epub.ps1 -BookDir .\book-07 -Title "The High Octave" -BookNumber 7 -OutputPath .\ebooks\07-The-High-Octave.epub
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$BookDir,

    [Parameter(Mandatory = $true)]
    [string]$Title,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath,

    [int]$BookNumber = 0,

    [string]$Author = 'The Margin of Error Series',

    [string]$SeriesName = 'The Margin of Error'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$resolvedBook = (Resolve-Path -Path $BookDir).Path
$manuscriptDir = Join-Path $resolvedBook 'manuscript'
if (-not (Test-Path -Path $manuscriptDir)) {
    Write-Error "Manuscript directory not found: $manuscriptDir"
    exit 1
}

$chapters = Get-ChildItem -Path $manuscriptDir -Filter 'ch-*.md' -File | Sort-Object Name
if ($chapters.Count -eq 0) {
    Write-Error "No ch-*.md files found in $manuscriptDir"
    exit 1
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Escape-Xml {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    return [System.Security.SecurityElement]::Escape($Text)
}

function Convert-InlineMarkdown {
    param([string]$Line)
    $escaped = Escape-Xml $Line
    # Bold (**text**) then italic (*text*)
    $escaped = [regex]::Replace($escaped, '\*\*([^*]+)\*\*', '<strong>$1</strong>')
    $escaped = [regex]::Replace($escaped, '(?<!\*)\*([^*]+)\*(?!\*)', '<em>$1</em>')
    return $escaped
}

function Convert-MarkdownToXhtmlBody {
    param([string[]]$Lines)

    $sb = New-Object System.Text.StringBuilder
    $paraBuffer = New-Object System.Collections.Generic.List[string]
    $chapterTitle = ''

    function Flush-Paragraph {
        param($Buffer, $Builder)
        if ($Buffer.Count -gt 0) {
            $joined = ($Buffer -join ' ').Trim()
            if ($joined.Length -gt 0) {
                [void]$Builder.AppendLine("  <p>$(Convert-InlineMarkdown $joined)</p>")
            }
            $Buffer.Clear()
        }
    }

    foreach ($line in $Lines) {
        $trimmed = $line.Trim()

        if ($trimmed -eq '') {
            Flush-Paragraph -Buffer $paraBuffer -Builder $sb
            continue
        }

        if ($trimmed -match '^---\s*$') {
            Flush-Paragraph -Buffer $paraBuffer -Builder $sb
            [void]$sb.AppendLine('  <hr class="scene-break" />')
            continue
        }

        if ($trimmed -match '^#\s+(.+)$') {
            Flush-Paragraph -Buffer $paraBuffer -Builder $sb
            $h1 = $matches[1].Trim()
            if ($chapterTitle -eq '') { $chapterTitle = $h1 }
            [void]$sb.AppendLine("  <h1>$(Convert-InlineMarkdown $h1)</h1>")
            continue
        }

        if ($trimmed -match '^##\s+(.+)$') {
            Flush-Paragraph -Buffer $paraBuffer -Builder $sb
            [void]$sb.AppendLine("  <h2>$(Convert-InlineMarkdown $matches[1].Trim())</h2>")
            continue
        }

        $paraBuffer.Add($trimmed)
    }

    Flush-Paragraph -Buffer $paraBuffer -Builder $sb

    return [PSCustomObject]@{
        Title = $chapterTitle
        Body  = $sb.ToString()
    }
}

function Add-TextEntry {
    param(
        [System.IO.Compression.ZipArchive]$Archive,
        [string]$EntryName,
        [string]$Content,
        [System.Text.Encoding]$Encoding,
        [System.IO.Compression.CompressionLevel]$Level = [System.IO.Compression.CompressionLevel]::Optimal
    )
    $entry = $Archive.CreateEntry($EntryName, $Level)
    $stream = $entry.Open()
    $bytes = $Encoding.GetBytes($Content)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Dispose()
}

$outDir = Split-Path -Path $OutputPath -Parent
if ($outDir -and -not (Test-Path -Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}
$resolvedOut = [System.IO.Path]::GetFullPath($OutputPath)
if (Test-Path -Path $resolvedOut) {
    Remove-Item -Path $resolvedOut -Force
}

$coverPath = Join-Path $resolvedBook 'cover.png'
$hasCover = Test-Path -Path $coverPath -PathType Leaf
$bookUuid = [guid]::NewGuid().ToString()
$modifiedUtc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

$chapterMeta = @()
$idx = 0
foreach ($ch in $chapters) {
    $idx++
    $lines = Get-Content -Path $ch.FullName -Encoding UTF8
    $parsed = Convert-MarkdownToXhtmlBody -Lines $lines
    $chTitle = if ($parsed.Title -ne '') { $parsed.Title } else { "Chapter $idx" }
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($ch.Name)
    $xhtmlName = "$baseName.xhtml"
    $itemId = "ch{0:D2}" -f $idx

    $xhtml = @"
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en">
<head>
  <meta charset="utf-8" />
  <title>$(Escape-Xml $chTitle)</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
$($parsed.Body.TrimEnd())
</body>
</html>
"@
    $chapterMeta += [PSCustomObject]@{
        Index    = $idx
        Id       = $itemId
        Href     = $xhtmlName
        Title    = $chTitle
        Xhtml    = $xhtml
    }
}

$styleCss = @"
body {
  font-family: Georgia, "Times New Roman", serif;
  line-height: 1.55;
  margin: 1.2em;
  color: #1a1a1a;
}
h1, h2 {
  font-family: "Segoe UI", Helvetica, Arial, sans-serif;
  line-height: 1.25;
  margin-top: 1.5em;
  margin-bottom: 0.8em;
}
p {
  margin-top: 0;
  margin-bottom: 0.85em;
  text-indent: 1.2em;
}
h1 + p, h2 + p, hr + p {
  text-indent: 0;
}
hr.scene-break {
  border: 0;
  border-top: 1px solid #999;
  width: 35%;
  margin: 1.6em auto;
}
.cover-wrap {
  text-align: center;
  margin: 0;
  padding: 0;
}
.cover-wrap img {
  max-width: 100%;
  max-height: 98vh;
}
"@

$containerXml = @"
<?xml version="1.0" encoding="utf-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml" />
  </rootfiles>
</container>
"@

$navLinks = ($chapterMeta | ForEach-Object {
    "      <li><a href=`"$($_.Href)`">$(Escape-Xml $_.Title)</a></li>"
}) -join "`n"

$navXhtml = @"
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="en">
<head>
  <meta charset="utf-8" />
  <title>Table of Contents</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
  <nav epub:type="toc" id="toc">
    <h1>Contents</h1>
    <ol>
$navLinks
    </ol>
  </nav>
</body>
</html>
"@

$ncxPoints = ($chapterMeta | ForEach-Object {
@"
    <navPoint id="navPoint-$($_.Index)" playOrder="$($_.Index)">
      <navLabel><text>$(Escape-Xml $_.Title)</text></navLabel>
      <content src="$($_.Href)" />
    </navPoint>
"@
}) -join "`n"

$tocNcx = @"
<?xml version="1.0" encoding="utf-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head>
    <meta name="dtb:uid" content="urn:uuid:$bookUuid" />
    <meta name="dtb:depth" content="1" />
    <meta name="dtb:totalPageCount" content="0" />
    <meta name="dtb:maxPageNumber" content="0" />
  </head>
  <docTitle><text>$(Escape-Xml $Title)</text></docTitle>
  <navMap>
$ncxPoints
  </navMap>
</ncx>
"@

$coverManifest = if ($hasCover) {
@"
    <item id="cover-image" href="cover.png" media-type="image/png" properties="cover-image" />
    <item id="cover-page" href="cover.xhtml" media-type="application/xhtml+xml" />
"@
} else { '' }

$coverMeta = if ($hasCover) { '    <meta name="cover" content="cover-image" />' } else { '' }
$seriesMeta = if ($BookNumber -gt 0) {
@"
    <meta property="belongs-to-collection" id="series">$(Escape-Xml $SeriesName)</meta>
    <meta refines="#series" property="collection-type">series</meta>
    <meta refines="#series" property="group-position">$BookNumber</meta>
"@
} else { '' }

$chManifest = ($chapterMeta | ForEach-Object {
    "    <item id=`"$($_.Id)`" href=`"$($_.Href)`" media-type=`"application/xhtml+xml`" />"
}) -join "`n"

$coverSpine = if ($hasCover) { '    <itemref idref="cover-page" />' } else { '' }
$chSpine = ($chapterMeta | ForEach-Object {
    "    <itemref idref=`"$($_.Id)`" />"
}) -join "`n"

$coverGuide = if ($hasCover) { '    <reference type="cover" title="Cover" href="cover.xhtml" />' } else { '' }

$contentOpf = @"
<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/opf/2007/opf" version="3.0" unique-identifier="BookId" xml:lang="en">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="BookId">urn:uuid:$bookUuid</dc:identifier>
    <dc:title>$(Escape-Xml $Title)</dc:title>
    <dc:language>en</dc:language>
    <dc:creator>$(Escape-Xml $Author)</dc:creator>
    <meta property="dcterms:modified">$modifiedUtc</meta>
$coverMeta
$seriesMeta
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav" />
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml" />
    <item id="style" href="style.css" media-type="text/css" />
$coverManifest
$chManifest
  </manifest>
  <spine toc="ncx">
$coverSpine
    <itemref idref="nav" />
$chSpine
  </spine>
  <guide>
$coverGuide
    <reference type="toc" title="Table of Contents" href="nav.xhtml" />
  </guide>
</package>
"@

$coverXhtml = @"
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en">
<head>
  <meta charset="utf-8" />
  <title>Cover</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
  <div class="cover-wrap">
    <img src="cover.png" alt="$(Escape-Xml $Title) Cover" />
  </div>
</body>
</html>
"@

$fs = [System.IO.File]::Open($resolvedOut, [System.IO.FileMode]::Create)
$zip = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    # mimetype MUST be first and uncompressed
    Add-TextEntry -Archive $zip -EntryName 'mimetype' -Content 'application/epub+zip' -Encoding $utf8NoBom -Level ([System.IO.Compression.CompressionLevel]::NoCompression)
    Add-TextEntry -Archive $zip -EntryName 'META-INF/container.xml' -Content $containerXml -Encoding $utf8NoBom
    Add-TextEntry -Archive $zip -EntryName 'OEBPS/content.opf' -Content $contentOpf -Encoding $utf8NoBom
    Add-TextEntry -Archive $zip -EntryName 'OEBPS/nav.xhtml' -Content $navXhtml -Encoding $utf8NoBom
    Add-TextEntry -Archive $zip -EntryName 'OEBPS/toc.ncx' -Content $tocNcx -Encoding $utf8NoBom
    Add-TextEntry -Archive $zip -EntryName 'OEBPS/style.css' -Content $styleCss -Encoding $utf8NoBom

    if ($hasCover) {
        $coverEntry = $zip.CreateEntry('OEBPS/cover.png', [System.IO.Compression.CompressionLevel]::Optimal)
        $coverStream = $coverEntry.Open()
        $coverBytes = [System.IO.File]::ReadAllBytes($coverPath)
        $coverStream.Write($coverBytes, 0, $coverBytes.Length)
        $coverStream.Dispose()

        Add-TextEntry -Archive $zip -EntryName 'OEBPS/cover.xhtml' -Content $coverXhtml -Encoding $utf8NoBom
    }

    foreach ($cm in $chapterMeta) {
        Add-TextEntry -Archive $zip -EntryName "OEBPS/$($cm.Href)" -Content $cm.Xhtml -Encoding $utf8NoBom
    }
} finally {
    $zip.Dispose()
    $fs.Dispose()
}

Write-Host "Built EPUB: $resolvedOut ($($chapterMeta.Count) chapters, Cover: $hasCover)" -ForegroundColor Green
