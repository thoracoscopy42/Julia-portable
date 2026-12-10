# Windows PowerShell 5.1+ / PowerShell 7; Windows x64.
# No administrator rights
param([switch]$CoreOnly)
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

# Generate a reusable launcher. Every invocation uses the local depot and project.
$launcher = Join-Path $root 'julia-local.cmd'
@"
@echo off
setlocal
set "JULIA_DEPOT_PATH=%~dp0.julia-depot;"
set "JULIA_LOAD_PATH=@;@stdlib"
if not defined JULIA_NUM_PRECOMPILE_TASKS set "JULIA_NUM_PRECOMPILE_TASKS=2"
"%~dp0.julia-runtime\$folder\bin\julia.exe" --startup-file=no "--project=%~dp0." %*
exit /b %ERRORLEVEL%
"@ | Set-Content -LiteralPath $launcher -Encoding ASCII

$packages = @('Distributions','StatsBase','Plots','DataFrames','CSV','XLSX','Roots','QuadGK','Optim')
if (-not $CoreOnly) { $packages += @('OrdinaryDiffEq','StochasticDiffEq','Symbolics') }
$install = Join-Path $runtime 'install-packages.jl'
@'
using Pkg
missing_packages = filter(p -> !haskey(Pkg.project().dependencies, p), ARGS)
if !isempty(missing_packages)
    Pkg.add(missing_packages)
end
Pkg.instantiate()
Pkg.precompile()
println("Packages ready.")
'@ | Set-Content -LiteralPath $install -Encoding ASCII

$test = Join-Path $runtime 'smoke-test.jl'
@'
ENV["GKSwstype"] = "100"
using Random, Statistics, LinearAlgebra
using Distributions, StatsBase, Plots, DataFrames, CSV, XLSX, Roots, QuadGK, Optim
Random.seed!(42)
t = 0:0.001:2
W = [0.0; cumsum(sqrt(0.001) .* randn(length(t)-1))]
@assert length(t) == length(W) == 2001
@assert isapprox(cdf(Normal(), 0), 0.5)
p = plot(t, W; xlabel="Time", ylabel="W(t)", legend=false)
output = joinpath(@__DIR__, "smoke-test.png")
savefig(p, output)
@assert isfile(output) && filesize(output) > 0
println("Smoke test passed: ", output)
'@ | Set-Content -LiteralPath $test -Encoding ASCII

Write-Host 'Installing and precompiling course packages...'
& $launcher $install @packages
if ($LASTEXITCODE -ne 0) { throw "Julia package setup failed (exit $LASTEXITCODE)." }
Write-Host 'Testing numerical libraries and plotting...'
& $launcher $test
if ($LASTEXITCODE -ne 0) { throw "Julia smoke test failed (exit $LASTEXITCODE)." }
Write-Host 'Environment ready!'
Write-Host "Project: $root"
Write-Host 'Run from the project directory:'
Write-Host '  .\julia-local.cmd                 (REPL)'
Write-Host '  .\julia-local.cmd zadanie1.jl      (script)'
Write-Host '  code --install-extension julialang.language-julia  (optional)'
