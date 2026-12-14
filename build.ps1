<#
.SYNOPSIS
    Bundler 1-klik untuk menggabungkan semua modul di ViolenceDistrict/src/ menjadi 1 file script.lua siap upload ke GitHub & dipakai di Delta Executor.
#>
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$srcDir = Join-Path $root "src"
$outFile = Join-Path $root "script.lua"

$modules = Get-ChildItem -Path $srcDir -Filter "*.lua" | Sort-Object Name
if ($modules.Count -eq 0) {
    throw "Tidak ada file .lua di dalam folder src/"
}

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$sb = [System.Text.StringBuilder]::new()
$totalLines = 0

foreach ($mod in $modules) {
    $lines = [System.IO.File]::ReadAllLines($mod.FullName, $utf8NoBom)
    $totalLines += $lines.Length
    foreach ($line in $lines) {
        [void]$sb.AppendLine($line)
    }
}

$finalText = $sb.ToString().TrimEnd("`r", "`n")
[System.IO.File]::WriteAllText($outFile, $finalText, $utf8NoBom)

$sizeKb = [Math]::Round((Get-Item $outFile).Length / 1KB, 1)
Write-Host ("Berhasil build ViolenceDistrict/script.lua dari {0} modul ({1} baris, {2} KB)" -f $modules.Count, $totalLines, $sizeKb) -ForegroundColor Green
