#!/usr/bin/env pwsh
[CmdletBinding()]
param(
    [switch]$Store,
    [string]$IdentityName,
    [string]$Publisher,
    [string]$PublisherDisplayName
)

$ErrorActionPreference = "Stop"

$identityArgs = @()
if ($Store) {
    if ($IdentityName -notmatch '^[A-Za-z0-9.-]{3,50}$' -or
        $IdentityName -eq 'XConnectTeam.XConnect' -or
        $Publisher -notmatch '^CN=\S' -or
        [string]::IsNullOrWhiteSpace($PublisherDisplayName)) {
        throw 'Supply IdentityName, Publisher and PublisherDisplayName exactly as shown in Partner Center Product identity.'
    }
    $identityArgs = @('--store', '--sign-msix=false', "--identity-name=$IdentityName",
        "--publisher=$Publisher", "--publisher-display-name=$PublisherDisplayName")
} elseif ($IdentityName -or $Publisher -or $PublisherDisplayName) {
    throw 'Partner Center identity parameters require -Store.'
}

if (-not $IsWindows) {
    throw 'MSIX packaging requires PowerShell 7 on Windows.'
}

. (Join-Path $PSScriptRoot 'windows_bundle_utils.ps1')
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $versionLine = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)\s*$'
    $version = if ($versionLine) { $versionLine.Matches[0].Groups[1].Value }
    if ($version -notmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\+(0|[1-9][0-9]*)$') {
        throw 'Expected pubspec version X.Y.Z+BUILD.'
    }
    $major, $minor, $patch, $build = $Matches[1], $Matches[2], $Matches[3], $Matches[4]
    # Preserve build-only upgrades while reserving the fourth Store field.
    $msixVersion = if ($Store) { "$major.$minor.$build.0" } else { "$major.$minor.$patch.$build" }
    foreach ($part in $msixVersion.Split('.')) {
        $number = 0
        if (-not [int]::TryParse($part, [ref]$number) -or $number -gt 65535) {
            throw "MSIX version fields must fit 0..65535: $msixVersion"
        }
    }
    if ($major -eq '0') { throw 'MSIX major version must be nonzero.' }

    $branchName = if ($env:BRANCH) { $env:BRANCH } elseif ($env:BRANCH_NAME) { $env:BRANCH_NAME } else { (git rev-parse --abbrev-ref HEAD 2>$null) }
    if ([string]::IsNullOrWhiteSpace($branchName)) { $branchName = 'unknown' }
    $buildId = if ($env:BUILD_ID) { $env:BUILD_ID } else { (git rev-parse --short=7 HEAD 2>$null) }
    if ([string]::IsNullOrWhiteSpace($buildId)) { $buildId = '0000000' }
    $buildDate = if ($env:BUILD_DATE) { $env:BUILD_DATE } else { (Get-Date -Format 'yyyy-MM-dd') }
    $accountDeletionEnabled = if ($env:XCONNECT_ACCOUNT_DELETION_ENABLED) { $env:XCONNECT_ACCOUNT_DELETION_ENABLED } else { 'true' }

    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' }
    bash ./build_scripts/build_windows.sh
    if ($LASTEXITCODE -ne 0) { throw 'Windows Go bridge/core build failed.' }
    flutter build windows --release `
        "--dart-define=BRANCH_NAME=$branchName" `
        "--dart-define=BUILD_ID=$buildId" `
        "--dart-define=BUILD_DATE=$buildDate" `
        "--dart-define=XCONNECT_ACCOUNT_DELETION_ENABLED=$accountDeletionEnabled"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows build failed.' }

    $releaseDir = Get-XConnectWindowsReleaseDir
    Copy-XConnectBridgeDll -ReleaseDir $releaseDir
    Copy-XConnectWintunDll -ReleaseDir $releaseDir

    $requiredFiles = @('xconnect.exe', 'flutter_windows.dll', 'libgo_native_bridge.dll',
        'bin/xconnect-core.exe', 'wintun.dll', 'bin/wintun.dll',
        'data/app.so', 'data/icudtl.dat')
    foreach ($file in $requiredFiles) {
        $item = Get-Item -LiteralPath (Join-Path $releaseDir $file)
        if ($item.PSIsContainer -or $item.Length -eq 0) {
            throw "Invalid Windows payload file: $file"
        }
    }
    $installer = Get-ChildItem -LiteralPath $releaseDir -File -Recurse |
        Where-Object Extension -in '.msi', '.msix', '.msixbundle', '.appx', '.appxbundle', '.zip' |
        Select-Object -First 1
    if ($installer) {
        throw "Use a clean Windows build directory. Found another installer or archive: $($installer.FullName)"
    }

    # MakeAppx packs the entire Release directory, so place the package outside it.
    $outputDir = New-Item -ItemType Directory -Force -Path 'build/windows/x64/msix'
    $candidateDir = New-Item -ItemType Directory -Path (Join-Path $outputDir.FullName ([guid]::NewGuid().ToString()))
    $outputName = if ($Store) { "xconnect-store-x64-$msixVersion" } else { "xconnect-local-x64-$msixVersion" }
    # msix:build only prepares files. create also packs them.
    dart run msix:create --architecture=x64 --build-windows=false --install-certificate=false `
        "--version=$msixVersion" "--output-path=$($candidateDir.FullName)" "--output-name=$outputName" @identityArgs
    if ($LASTEXITCODE -ne 0) { throw 'MSIX creation failed.' }

    $packagePath = Join-Path $candidateDir.FullName "$outputName.msix"
    $archive = [IO.Compression.ZipFile]::OpenRead($packagePath)
    try {
        # msix:create supplies the VC runtime itself.
        foreach ($file in ($requiredFiles + @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll'))) {
            $entry = $archive.GetEntry($file)
            if (-not $entry -or $entry.Length -eq 0) { throw "Missing MSIX payload: $file" }
        }
        $manifestEntry = $archive.GetEntry('AppxManifest.xml')
        if (-not $manifestEntry) { throw 'Missing MSIX manifest.' }
        $reader = [IO.StreamReader]::new($manifestEntry.Open())
        try { [xml]$manifest = $reader.ReadToEnd() } finally { $reader.Dispose() }
        $identity = $manifest.Package.Identity
        if (-not $identity -or $identity.GetAttribute('Version') -cne $msixVersion -or
            $identity.GetAttribute('ProcessorArchitecture') -cne 'x64') {
            throw 'MSIX manifest version or architecture does not match the requested package.'
        }
        if ($Store -and ($identity.GetAttribute('Name') -cne $IdentityName -or
            $identity.GetAttribute('Publisher') -cne $Publisher -or
            $manifest.Package.Properties.PublisherDisplayName -cne $PublisherDisplayName)) {
            throw 'MSIX manifest identity does not match the supplied Partner Center identity.'
        }
        $capabilities = $manifest.SelectNodes("//*[local-name()='Capabilities']/*")
        foreach ($name in @('internetClient', 'runFullTrust')) {
            if ($name -cnotin ($capabilities | ForEach-Object { $_.GetAttribute('Name') })) {
                throw "Missing MSIX capability: $name"
            }
        }
        if ($Store -and $archive.GetEntry('AppxSignature.p7x')) {
            throw 'The Store package must be unsigned.'
        }
    } finally {
        $archive.Dispose()
    }
    $validatedPath = Join-Path $outputDir.FullName "$outputName.msix"
    Move-Item -LiteralPath $packagePath -Destination $validatedPath -Force
    Remove-Item -LiteralPath $candidateDir.FullName
    Write-Host "Validated MSIX: $validatedPath"
} finally {
    Pop-Location
}
