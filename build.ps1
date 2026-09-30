param(
    [bool]$Build = $true,
    [bool]$Pack = $false
)

# Make sure the MSVC dev environment (cl.exe, INCLUDE/LIB, etc.) is loaded.
# If not, locate vcvars64.bat via vswhere and import its environment into
# this process, so `.\build.ps1` works from a plain PowerShell window too.
if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue))
{
    Write-Host "MSVC environment not detected, locating Visual Studio..."

    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswhere))
    {
        throw "Could not find vswhere.exe. Please run this script from a 'Developer PowerShell for VS' prompt, or install Visual Studio with the 'Desktop development with C++' workload."
    }

    $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vsPath)
    {
        throw "Could not find a Visual Studio installation with the C++ build tools ('Desktop development with C++' workload). Please install it and try again."
    }

    $vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
    if (-not (Test-Path $vcvars))
    {
        throw "Could not find vcvars64.bat at '$vcvars'."
    }

    Write-Host "Loading MSVC environment from $vcvars"
    $envDump = cmd /c "call `"$vcvars`" >nul 2>&1 && set"
    foreach ($line in $envDump)
    {
        if ($line -match '^([^=]+)=(.*)$')
        {
            Set-Item -Path "env:$($matches[1])" -Value $matches[2]
        }
    }

    if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue))
    {
        throw "Failed to load the MSVC environment from vcvars64.bat."
    }
}

$MD_VERSION = (Get-Content -Path .\docs\release-notes.md -First 1).Trim('#', ' ')

Write-Host "version $MD_VERSION"

$env:VERSION=$MD_VERSION

Write-Host "configuring..."
cmake -B build -S . -DCMAKE_BUILD_TYPE=Release --preset x64-debug

if ($Build)
{
    Write-Host "building..."
    cmake --build build --config Release
}

if ($Pack)
{
    Write-Host "packaging..."
    cpack --config build/CPackConfig.cmake -C Release
}
