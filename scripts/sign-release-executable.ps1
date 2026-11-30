param(
    [Parameter(Mandatory = $true)]
    [string]$ExecutablePath,

    [Parameter(Mandatory = $true)]
    [string]$Description
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $env:SIGNING_PFX_BASE64 -or -not $env:SIGNING_PFX_PASSWORD) {
    throw 'Both SIGNING_PFX_BASE64 and SIGNING_PFX_PASSWORD are required for releases.'
}
if (-not $env:RUNNER_TEMP) {
    throw 'RUNNER_TEMP is required to store the temporary signing certificate.'
}

$certificate = Join-Path $env:RUNNER_TEMP ([IO.Path]::GetRandomFileName() + '.pfx')
try {
    try {
        $certificateBytes = [Convert]::FromBase64String($env:SIGNING_PFX_BASE64)
    } catch {
        throw 'SIGNING_PFX_BASE64 must contain the Base64-encoded contents of the PFX file. Replace the GitHub Actions secret with the output of the encoding command in the README.'
    }
    [IO.File]::WriteAllBytes($certificate, $certificateBytes)
    & (Join-Path $PSScriptRoot 'sign-windows-executable.ps1') `
        -CertificatePath $certificate `
        -CertificatePassword $env:SIGNING_PFX_PASSWORD `
        -ExecutablePath $ExecutablePath `
        -Description $Description `
        -AllowUntrustedTestCertificate
} finally {
    if (Test-Path -LiteralPath $certificate) {
        Remove-Item -LiteralPath $certificate -Force
    }
}
