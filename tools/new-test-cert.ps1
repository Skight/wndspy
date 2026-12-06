# ============================================================================
#  Create / remove a LOCAL TEST code-signing certificate.
#
#  This cert lives in Cert:\CurrentUser\My only. It is self-signed, so it has
#  NO public trust chain: Smart App Control will still block builds signed with
#  it. Its only purpose is to exercise the signing pipeline (order, timestamp,
#  embedded-DLL hash check) before a real public certificate is available.
#
#  Usage:
#     powershell -ExecutionPolicy Bypass -File tools\new-test-cert.ps1
#     powershell -ExecutionPolicy Bypass -File tools\new-test-cert.ps1 -Remove
# ============================================================================
param([switch]$Remove)

$subject = 'CN=WndSpy TEST Signing (NOT FOR RELEASE)'

if ($Remove) {
    $found = Get-ChildItem 'Cert:\CurrentUser\My' | Where-Object { $_.Subject -eq $subject }
    if (-not $found) { Write-Host 'no test cert found, nothing to do'; exit 0 }
    foreach ($c in $found) {
        Remove-Item -LiteralPath ("Cert:\CurrentUser\My\" + $c.Thumbprint) -Force
        Write-Host "removed $($c.Thumbprint)"
    }
    exit 0
}

$existing = Get-ChildItem 'Cert:\CurrentUser\My' | Where-Object { $_.Subject -eq $subject } | Select-Object -First 1
if ($existing) {
    Write-Host "reusing existing test cert"
    Write-Host ("thumbprint = " + $existing.Thumbprint)
    exit 0
}

$cert = New-SelfSignedCertificate `
    -Type CodeSigningCert `
    -Subject $subject `
    -CertStoreLocation 'Cert:\CurrentUser\My' `
    -KeyExportPolicy Exportable `
    -KeyUsage DigitalSignature `
    -NotAfter (Get-Date).AddYears(1)

Write-Host 'created test cert (self-signed, NOT trusted by Smart App Control)'
Write-Host ("subject    = " + $cert.Subject)
Write-Host ("thumbprint = " + $cert.Thumbprint)
Write-Host ("expires    = " + $cert.NotAfter)
