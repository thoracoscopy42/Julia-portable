@echo off
setlocal

set "JULIA_DEPOT_PATH=%~dp0.julia-depot;"
set "JULIA_LOAD_PATH=@;@stdlib"
set "JULIA_CPU_TARGET=generic"

"%~dp0.julia-runtime\julia-1.13.5\bin\julia.exe" --startup-file=no "--project=%~dp0." %*

exit /b %ERRORLEVEL%