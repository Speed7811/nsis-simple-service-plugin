[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Files,
    [switch]$SavePin,
    [switch]$WithSha1,
    [string]$JsignJar,
    [string]$CertificateFile = 'Certificate.pem',
    [string]$KeyAlias = 'X.509 Certificate for PIV Authentication',
    [string[]]$TimestampUrls = @('http://timestamp.digicert.com', 'http://timestamp.sectigo.com'),
    [string]$YubicoPivToolBin = 'C:\Program Files\Yubico\Yubico PIV Tool\bin',
    [string]$PinFile = (Join-Path $env:LOCALAPPDATA 'Speed-Soft\CodeSigning\YubiKeyPin.dpapi')
)

$ErrorActionPreference = 'Stop'

function Exit-WithMessage([string]$Message) {
    Write-Host $Message -ForegroundColor Red
    exit 1
}

function Read-YubiKeyPin {
    $SecurePin = Read-Host -Prompt 'YubiKey PIN' -AsSecureString
    if ($SecurePin.Length -eq 0) {
        Exit-WithMessage 'No YubiKey PIN entered.'
    }
    $SecurePin
}

if ($SavePin) {
    $SecurePin = Read-YubiKeyPin
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $PinFile) | Out-Null
    $SecurePin | ConvertFrom-SecureString | Set-Content -LiteralPath $PinFile -Encoding Ascii
    Write-Host "Saved: $PinFile"
    exit 0
}

if (-not $Files) {
    Exit-WithMessage 'No files to sign.'
}
if (-not $JsignJar) {
    Exit-WithMessage 'Missing -JsignJar.'
}

$JsignJar = [System.IO.Path]::Combine($PSScriptRoot, $JsignJar)
$CertificateFile = [System.IO.Path]::Combine($PSScriptRoot, $CertificateFile)
foreach ($RequiredFile in @($JsignJar, $CertificateFile) + $Files) {
    if (-not (Test-Path -LiteralPath $RequiredFile)) {
        Exit-WithMessage "Not found: $RequiredFile"
    }
}

$Signatures = @(@{ Digest = 'SHA-256'; TimestampMode = 'RFC3161' })
if ($WithSha1) {
    $Signatures = @(@{ Digest = 'SHA-1'; TimestampMode = 'Authenticode' }) + $Signatures
}

if (Test-Path -LiteralPath $PinFile) {
    $SecurePin = Get-Content -LiteralPath $PinFile | ConvertTo-SecureString
} else {
    $SecurePin = Read-YubiKeyPin
}

$JsignArguments = @(
    '-jar', $JsignJar,
    '--storetype', 'YUBIKEY',
    '--storepass', 'env:YUBIKEY_PIN',
    '--alias', $KeyAlias,
    '--certfile', $CertificateFile,
    '--tsaurl', ($TimestampUrls -join ',')
)

$env:PATH = "$YubicoPivToolBin;$env:PATH"
$env:YUBIKEY_PIN = [System.Net.NetworkCredential]::new('', $SecurePin).Password
$ExitCode = 0
$ReplaceExistingSignatures = @('--replace')
try {
    foreach ($Signature in $Signatures) {
        & java @JsignArguments --alg $Signature.Digest --tsmode $Signature.TimestampMode @ReplaceExistingSignatures $Files
        $ExitCode = $LASTEXITCODE
        if ($ExitCode -ne 0) {
            break
        }
        $ReplaceExistingSignatures = @()
    }
} finally {
    Remove-Item -LiteralPath Env:YUBIKEY_PIN
}

if ($ExitCode -ne 0) {
    exit $ExitCode
}

$NotValid = Get-AuthenticodeSignature -LiteralPath $Files | Where-Object Status -ne 'Valid'
if ($NotValid) {
    $NotValid | Format-Table -AutoSize Path, Status, StatusMessage
    exit 1
}
Write-Host "Signed: $($Files.Count) file(s)"
