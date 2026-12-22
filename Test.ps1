# Exercise the packaged code, including both preprocessor paths.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dir = Join-Path ([IO.Path]::GetTempPath()) ("TopTimes-" + [guid]::NewGuid())
try {
    [IO.Compression.ZipFile]::ExtractToDirectory("$PSScriptRoot/TopTimes.op", $dir)
    $source = Join-Path $PSScriptRoot 'plugin'
    $files = @(Get-ChildItem $source -File -Recurse)
    if (@(Get-ChildItem $dir -File -Recurse).Count -ne $files.Count) { throw 'Wrong file count' }
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($source.Length + 1)
        if ((Get-FileHash "$dir/$relative").Hash -ne (Get-FileHash $file.FullName).Hash) { throw "Stale package entry $relative" }
    }
    $meta = Get-Content "$dir/info.toml" -Raw
    if ($meta -notmatch '(?m)^name = "Top Times"\r?$' -or $meta -notmatch '(?m)^version = "1\.1"\r?$' -or $meta -notmatch '(?m)^module = "TopTimes"\r?$') { throw 'Unexpected slopMarket identity' }
    $page = Get-Content "$PSScriptRoot/SLOPMARKET.md" -Raw
    if (!$page.StartsWith('# Top Times') -or !$page.Contains("`n- ")) { throw 'Invalid market page' }
    foreach ($suite in 'display','finish','history') {
        & node "$PSScriptRoot/tests/$suite.cjs" $dir
        if ($LASTEXITCODE) { throw "$suite regression failed" }
    }
    Write-Output "Verified $($files.Count) files and slopMarket metadata."
} finally {
    if (Test-Path -LiteralPath $dir) {
        $resolved = (Resolve-Path -LiteralPath $dir).Path
        if ((Split-Path $resolved -Leaf) -match '^TopTimes-[0-9a-f-]{36}$' -and (Split-Path $resolved -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
