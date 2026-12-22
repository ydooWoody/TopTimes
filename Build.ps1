# Build one slopMarket asset for both game targets. No install or network access.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Join-Path $PSScriptRoot 'plugin'
$out = Join-Path $PSScriptRoot 'TopTimes.op'
$temp = "$out.$([guid]::NewGuid()).tmp"
$files = @('info.toml') + @(Get-ChildItem "$root/src" -File -Filter '*.as' | Sort-Object Name | ForEach-Object { "src/$($_.Name)" })
if ($files -notcontains 'src/Main.as') { throw 'Missing plugin entry point' }
try {
    $zip = [IO.Compression.ZipFile]::Open($temp, 'Create')
    try {
        foreach ($file in $files) {
            $entry = $zip.CreateEntry($file)
            $entry.LastWriteTime = [DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
            $stream = $entry.Open()
            try {
                $bytes = [IO.File]::ReadAllBytes("$root/$file")
                $stream.Write($bytes,0,$bytes.Length)
            } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    Copy-Item -LiteralPath $temp -Destination $out -Force
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
Get-FileHash -LiteralPath $out
