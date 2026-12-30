# Exercise the packaged code, including both preprocessor paths.
param([string] $ReleaseTag = '')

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
    if ($meta -cnotmatch '(?m)^name = "Top Times"\r?$' -or $meta -cnotmatch '(?m)^author = "ydooWoody"\r?$' -or $meta -cnotmatch '(?m)^module = "TopTimes"\r?$') { throw 'Unexpected slopMarket identity' }
    $versions = [regex]::Matches($meta, '(?m)^version = "([0-9]{1,4}(?:\.[0-9]{1,4}){1,3})"\r?$')
    if ($versions.Count -ne 1) { throw 'Expected one numeric release version' }
    $version = $versions[0].Groups[1].Value
    if ($ReleaseTag -and $ReleaseTag -cne "v$version") { throw "Release tag must match v$version" }
    $heading = Get-Content -LiteralPath "$PSScriptRoot/README.md" -TotalCount 1
    $notes = Get-Content -LiteralPath "$PSScriptRoot/CHANGELOG.md" | Where-Object { $_ -match '^## ' } | Select-Object -First 1
    if ($heading -cne "# Top Times $version" -or $notes -cne "## $version") { throw 'Release notes or README version mismatch' }
    $page = Get-Content "$PSScriptRoot/SLOPMARKET.md" -Raw
    if (!$page.StartsWith('# Top Times') -or !$page.Contains("`n- ")) { throw 'Invalid market page' }
    foreach ($suite in 'display','finish','history','history-window','performance') {
        & node "$PSScriptRoot/tests/$suite.cjs" $dir
        if ($LASTEXITCODE) { throw "$suite regression failed" }
    }
    Write-Output "Verified $($files.Count) files and slopMarket metadata for Top Times v$version."
} finally {
    if (Test-Path -LiteralPath $dir) {
        $resolved = (Resolve-Path -LiteralPath $dir).Path
        if ((Split-Path $resolved -Leaf) -match '^TopTimes-[0-9a-f-]{36}$' -and (Split-Path $resolved -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/')) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
