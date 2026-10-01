<#
.SYNOPSIS
    Dev-only: registers a locally-built bt.exe with Windows as a browser candidate,
    without running the full MSI installer. Mirrors the registry keys defined in
    resources/wix/patch.xml (HKCU scope only, so no admin rights required).

.NOTES
    This only makes bt.exe show up in Settings > Apps > Default apps.
    Windows 11 still requires you to manually select it there - apps cannot
    silently become the default browser.
#>

param(
    [string]$ExePath = "$PSScriptRoot\build\bt\bt.exe"
)

if (-not (Test-Path $ExePath))
{
    throw "bt.exe not found at '$ExePath'. Build it first (.\build.ps1) or pass -ExePath."
}
$ExePath = (Resolve-Path $ExePath).Path

Write-Host "Registering $ExePath as 'Browser Tamer'..."

function Set-Reg($Path, $Name, $Value) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    if ([string]::IsNullOrEmpty($Name)) {
        Set-Item -Path $Path -Value $Value
    } else {
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType String -Force | Out-Null
    }
}

$exeCmd = "`"$ExePath`""
$exeOpenCmd = "`"$ExePath`" `"%1`""

# custom protocol (x-bt)
Set-Reg "HKCU:\Software\Classes\x-bt\shell\open\command" "" $exeOpenCmd
Set-Reg "HKCU:\Software\Classes\x-bt" "" "URL:BrowserTamer Protocol"
Set-Reg "HKCU:\Software\Classes\x-bt" "URL Protocol" ""

# StartMenuInternet client entry
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer" "" "Browser Tamer"
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\DefaultIcon" "" "$ExePath,0"
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\shell\open\command" "" $exeCmd
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities" "ApplicationName" "Browser Tamer"
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities" "ApplicationDescription" "Redirects open URLs to a browser of your choice."
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities" "ApplicationIcon" "$ExePath,0"

# URL / file associations
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities\URLAssociations" "x-bt" "BrowserTamerHTM"
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities\URLAssociations" "http" "BrowserTamerHTM"
Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities\URLAssociations" "https" "BrowserTamerHTM"

$fileAssoc = @{
    ".htm"   = "BrowserTamerHTM"
    ".html"  = "BrowserTamerHTM"
    ".mht"   = "BrowserTamerHTM"
    ".mhtml" = "BrowserTamerHTM"
    ".shtml" = "BrowserTamerHTM"
    ".svg"   = "BrowserTamerHTM"
    ".webp"  = "BrowserTamerHTM"
    ".xht"   = "BrowserTamerHTM"
    ".xhtml" = "BrowserTamerHTM"
    ".pdf"   = "BrowserTamerPDF"
    ".epub"  = "BrowserTamerEPUB"
}
foreach ($kv in $fileAssoc.GetEnumerator())
{
    Set-Reg "HKCU:\Software\Clients\StartMenuInternet\BrowserTamer\Capabilities\FileAssociations" $kv.Key $kv.Value
}

# protocol handler ProgIDs
foreach ($progId in @(
    @{ Id = "BrowserTamerHTM";  Icon = 0 },
    @{ Id = "BrowserTamerPDF";  Icon = 1 },
    @{ Id = "BrowserTamerEPUB"; Icon = 2 }
))
{
    $base = "HKCU:\Software\Classes\$($progId.Id)"
    Set-Reg $base "" "Browser Tamer Document"
    Set-Reg "$base\Application" "ApplicationDescription" "Redirects open URLs to a browser of your choice."
    Set-Reg "$base\Application" "ApplicationName" "Browser Tamer"
    Set-Reg "$base\DefaultIcon" "" "$ExePath,$($progId.Icon)"
    Set-Reg "$base\shell\open\command" "" $exeOpenCmd
}

# register with Windows as a selectable application
Set-Reg "HKCU:\Software\RegisteredApplications" "Browser Tamer" "Software\Clients\StartMenuInternet\BrowserTamer\Capabilities"

Write-Host "Done. Open Settings > Apps > Default apps and search for 'Browser Tamer' to select it."
