# Windows PowerShell 5.1+ / PowerShell 7; Windows x64.
# No administrator rights, no global PATH changes.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') {
    throw 'This script requires x64 Windows.'
}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$root = $PSScriptRoot
$version = '1.13.4'
$series = ($version.Split('.')[0..1] -join '.')
$runtime = Join-Path $root '.julia-runtime'
$depot = Join-Path $root '.julia-depot'
$folder = "julia-$version"
$archiveName = "julia-$version-win64.zip"
$archive = Join-Path $runtime $archiveName
$checksums = Join-Path $runtime "julia-$version.sha256"
$julia = Join-Path (Join-Path $runtime $folder) 'bin\julia.exe'
New-Item -ItemType Directory -Force -Path $runtime,$depot | Out-Null

if (-not (Test-Path -LiteralPath $julia -PathType Leaf)) {
    Write-Host "Downloading Julia $version..."
    $base = 'https://julialang-s3.julialang.org/bin'
    Invoke-WebRequest -UseBasicParsing -Uri "$base/checksums/julia-$version.sha256" -OutFile $checksums
    Invoke-WebRequest -UseBasicParsing -Uri "$base/winnt/x64/$series/$archiveName" -OutFile $archive
    $pattern = '^\s*([0-9a-fA-F]{64})\s+\*?' + [regex]::Escape($archiveName) + '\s*$'
    $expected = $null
    foreach ($line in Get-Content -LiteralPath $checksums) {
        if ($line -match $pattern) { $expected = $Matches[1]; break }
    }
    if (-not $expected) { throw 'Official SHA256 checksum not found.' }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expected) {
        throw 'SHA256 mismatch. Archive will not be extracted.'
    }
    Write-Host 'Extracting Julia...'
    Expand-Archive -LiteralPath $archive -DestinationPath $runtime -Force
    if (-not (Test-Path -LiteralPath $julia -PathType Leaf)) { throw 'Julia executable not found after extraction.' }
    Remove-Item -LiteralPath $archive,$checksums -Force
}

# Keep the minimal project separate from any previously installed full project.
$project = Join-Path $root '.julia-basic'
New-Item -ItemType Directory -Force -Path $project | Out-Null
$launcher = Join-Path $root 'julia-basic.cmd'
@"
@echo off
setlocal
set "JULIA_DEPOT_PATH=%~dp0.julia-depot;"
set "JULIA_LOAD_PATH=@;@stdlib"
"%~dp0.julia-runtime\$folder\bin\julia.exe" --startup-file=no "--project=%~dp0.julia-basic" %*
exit /b %ERRORLEVEL%
"@ | Set-Content -LiteralPath $launcher -Encoding ASCII

$install = Join-Path $runtime 'install-basic.jl'
@'
using Pkg
packages = ["Distributions", "Plots"]
missing_packages = filter(p -> !haskey(Pkg.project().dependencies, p), packages)
if !isempty(missing_packages)
    Pkg.add(missing_packages)
end
Pkg.instantiate()
println("Basic environment ready. First imports may take longer.")
'@ | Set-Content -LiteralPath $install -Encoding ASCII

$previous = $env:JULIA_PKG_PRECOMPILE_AUTO
try {
    $env:JULIA_PKG_PRECOMPILE_AUTO = '0'
    & $launcher $install
    if ($LASTEXITCODE -ne 0) { throw "Julia package setup failed (exit $LASTEXITCODE)." }
} finally {
    $env:JULIA_PKG_PRECOMPILE_AUTO = $previous
}
Write-Host 'Run: .\julia-basic.cmd zadanie1.jl'
Write-Host 'REPL: .\julia-basic.cmd'
