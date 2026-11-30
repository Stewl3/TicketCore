Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$testRoot = Join-Path ([IO.Path]::GetTempPath()) ("ticketcore-signing-" + [guid]::NewGuid())
$originalBase64 = $env:SIGNING_PFX_BASE64
$originalPassword = $env:SIGNING_PFX_PASSWORD
$originalRunnerTemp = $env:RUNNER_TEMP
New-Item -ItemType Directory -Path $testRoot | Out-Null

try {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\scripts\sign-release-executable.ps1') -Destination $testRoot
    @'
param($CertificatePath, $CertificatePassword, $ExecutablePath, $Description, [switch]$AllowUntrustedTestCertificate)
if (([IO.File]::ReadAllText($CertificatePath) -ne 'test certificate') -or
    $CertificatePassword -ne 'test password' -or
    $ExecutablePath -ne 'test.exe' -or
    -not $AllowUntrustedTestCertificate) {
    throw 'Signing arguments were not forwarded correctly.'
}
if ($Description -eq 'failure') {
    throw 'Simulated signing failure.'
}
'@ | Set-Content -LiteralPath (Join-Path $testRoot 'sign-windows-executable.ps1')
    $script = Join-Path $testRoot 'sign-release-executable.ps1'
    $env:RUNNER_TEMP = $testRoot
    $env:SIGNING_PFX_BASE64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('test certificate'))
    $env:SIGNING_PFX_PASSWORD = 'test password'

    foreach ($missing in @('both', 'certificate', 'password')) {
        $base64 = $env:SIGNING_PFX_BASE64
        $password = $env:SIGNING_PFX_PASSWORD
        if ($missing -ne 'password') { $env:SIGNING_PFX_BASE64 = '' }
        if ($missing -ne 'certificate') { $env:SIGNING_PFX_PASSWORD = '' }
        $errorMessage = ''
        try {
            & $script -ExecutablePath 'test.exe' -Description 'success'
        } catch {
            $errorMessage = $_.Exception.Message
        } finally {
            $env:SIGNING_PFX_BASE64 = $base64
            $env:SIGNING_PFX_PASSWORD = $password
        }
        if ($errorMessage -notmatch 'Both SIGNING_PFX_BASE64 and SIGNING_PFX_PASSWORD are required') {
            throw "Missing $missing credentials did not fail as expected: $errorMessage"
        }
    }

    $base64 = $env:SIGNING_PFX_BASE64
    $env:SIGNING_PFX_BASE64 = 'not valid base64!'
    $errorMessage = ''
    try {
        & $script -ExecutablePath 'test.exe' -Description 'success'
    } catch {
        $errorMessage = $_.Exception.Message
    } finally {
        $env:SIGNING_PFX_BASE64 = $base64
    }
    if ($errorMessage -notmatch 'SIGNING_PFX_BASE64 must contain the Base64-encoded contents of the PFX file') {
        throw "Invalid Base64 did not fail as expected: $errorMessage"
    }
    if (@(Get-ChildItem -LiteralPath $testRoot -Filter '*.pfx').Count -ne 0) {
        throw 'Temporary certificate was not removed after invalid Base64.'
    }

    & $script -ExecutablePath 'test.exe' -Description 'success'
    if (@(Get-ChildItem -LiteralPath $testRoot -Filter '*.pfx').Count -ne 0) {
        throw 'Temporary certificate was not removed after signing.'
    }

    $errorMessage = ''
    try {
        & $script -ExecutablePath 'test.exe' -Description 'failure'
    } catch {
        $errorMessage = $_.Exception.Message
    }
    if ($errorMessage -ne 'Simulated signing failure.') {
        throw "Signing failure was not propagated: $errorMessage"
    }
    if (@(Get-ChildItem -LiteralPath $testRoot -Filter '*.pfx').Count -ne 0) {
        throw 'Temporary certificate was not removed after a signing failure.'
    }
    Write-Host 'Release signing checks passed.'
} finally {
    $env:SIGNING_PFX_BASE64 = $originalBase64
    $env:SIGNING_PFX_PASSWORD = $originalPassword
    $env:RUNNER_TEMP = $originalRunnerTemp
    Remove-Item -LiteralPath $testRoot -Recurse -Force
}
