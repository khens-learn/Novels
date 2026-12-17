# Novels Automation Scripts

Native Windows PowerShell 5.1 scripts (no external Python or Pandoc dependencies required).

## 1. `Lint-Book.ps1` — Deterministic Quality Gate
Checks chapter word counts, H1 headings, filter-verb crutches, and hard series rules (Earth anachronisms, currency, and imperial units).

```powershell
# Lint drafted chapters in book-06
powershell -ExecutionPolicy Bypass -File .\scripts\Lint-Book.ps1 -BookDir .\book-06

# Lint book-07 chapters + bible/, characters/, and outline/
powershell -ExecutionPolicy Bypass -File .\scripts\Lint-Book.ps1 -BookDir .\book-07 -IncludeCanon
```

## 2. `Build-Epub.ps1` — EPUB 3.0 Compiler
Packages `manuscript\ch-*.md` (and `cover.png` if present) into a valid EPUB 3.0 archive.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Build-Epub.ps1 `
  -BookDir .\book-07 `
  -Title "The High Octave" `
  -BookNumber 7 `
  -OutputPath .\ebooks\07-The-High-Octave.epub
```
