# ============================================================================
#  WndSpy code signing driver (Smart App Control compliance)
#
#  WHY: Smart App Control on Windows 11 blocks binaries that have no valid
#  signature from a CA in the Microsoft Trusted Root Program. It checks EVERY
#  executable file that gets loaded, not only the exe the user double-clicks.
#  WndSpy.exe writes its embedded WndSpy.dll back to disk and calls
#  LoadLibrary() on it, so that DLL must be signed too.
#
#  SIGN ORDER (this order is mandatory, do not change it):
#     1. build WndSpyLib                  -> Source\WndSpyLib\<Cfg>\WndSpy.dll
#     2. sign the DLL
#     3. recompile resources + link exe   (embeds the SIGNED dll bytes)
#     4. sign the exe
#  build.bat performs these four steps automatically:
#     build.bat Release Win32 sign
#
#  Credentials (one of):
#     -SubjectName "Certum Open Source Code Signing"   (SimplySign / cert store)
#     -Thumbprint  <sha1 thumbprint>
#     -PfxPath     <file> [-PfxPassword <pwd>]
#  or put them in sign.config.json at the repo root (git-ignored).
# ============================================================================
[CmdletBinding()]
param(
    [ValidateSet('sign', 'verify')]
    [string]$Action = 'sign',

    [ValidateSet('all', 'dll', 'exe')]
    [string]$Target = 'all',

    [string]$SubjectName,
    [string]$Thumbprint,
    [string]$PfxPath,
    [string]$PfxPassword,
    [string]$TimestampUrl,
    [string]$Config = 'Release',
    [string]$Platform = 'Win32'
)

$ErrorActionPreference = 'Stop'
$script:repoRoot = Split-Path -Parent $PSScriptRoot
$script:signTool = $null

function Write-Step($m) { Write-Host "[SIGN] $m" -ForegroundColor Cyan }
function Write-Ok($m) { Write-Host " [OK] $m" -ForegroundColor Green }
function Fail($m) {
    Write-Host "[FAIL] $m" -ForegroundColor Red
    exit 1
}

function Get-OneTimeConfig {
    $cfg = Join-Path $script:repoRoot 'sign.config.json'
    if (-not (Test-Path -LiteralPath $cfg)) { return $null }
    Write-Step "reading $cfg"
    return Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-SignToolPath {
    $base = 'C:\Program Files (x86)\Windows Kits\10\bin'
    $cands = @()
    if (Test-Path -LiteralPath $base) {
        foreach ($d in Get-ChildItem -LiteralPath $base -Directory) {
            try { $v = [version]$d.Name } catch { continue }
            foreach ($arch in @('x64', 'x86')) {
                $p = Join-Path $d.FullName "$arch\signtool.exe"
                if (Test-Path -LiteralPath $p) {
                    $rank = 1
                    if ($arch -eq 'x64') { $rank = 2 }
                    $cands += [pscustomobject]@{ Ver = $v; Arch = $rank; Path = $p }
                }
            }
        }
    }
    if ($cands.Count -eq 0) {
        Fail 'signtool.exe not found. Install the Windows SDK signing tools (Windows Kits\10\bin).'
    }
    # newest SDK first, x64 before x86
    return ($cands | Sort-Object -Property Arch, Ver -Descending | Select-Object -First 1).Path
}

function Get-TargetFile([string]$kind) {
    if ($kind -eq 'dll') {
        return Join-Path $script:repoRoot "Source\WndSpyLib\$Config\WndSpy.dll"
    }
    return Join-Path $script:repoRoot "bin\$Config\$Platform\WndSpy.exe"
}

function Get-SignArgs([string]$file) {
    $a = @('sign', '/v', '/fd', 'SHA256', '/td', 'SHA256', '/tr', $TimestampUrl)
    if ($PfxPath) {
        $a += @('/f', $PfxPath)
        if ($PfxPassword) { $a += @('/p', $PfxPassword) }
    }
    elseif ($Thumbprint) {
        $a += @('/sha1', $Thumbprint)
    }
    elseif ($SubjectName) {
        # signtool /n matches a plain substring of the CN; a leading "CN=" or a
        # full distinguished name silently selects nothing. Strip it down.
        $n = $SubjectName
        if ($n -match '^\s*CN\s*=\s*([^,]+)') { $n = $Matches[1].Trim() }
        $a += @('/n', $n)
    }
    else {
        Fail 'No signing identity. Use -SubjectName | -Thumbprint | -PfxPath, or create sign.config.json.'
    }
    $a += @('/d', 'WndSpy', $file)
    return $a
}

function Invoke-SignFile([string]$file) {
    if (-not (Test-Path -LiteralPath $file)) { Fail "missing file: $file" }
    Write-Step "signing $file"
    & $script:signTool @(Get-SignArgs $file)
    if ($LASTEXITCODE -ne 0) { Fail "sign failed (exit $LASTEXITCODE): $file" }
    Write-Ok "signed $file"
}

function Get-PeRcData([string]$path) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $u16 = { param($o) [System.BitConverter]::ToUInt16($bytes, $o) }
    $u32 = { param($o) [System.BitConverter]::ToUInt32($bytes, $o) }

    $eLfanew = & $u32 0x3C
    if (-not ($bytes[$eLfanew] -eq 0x50 -and $bytes[$eLfanew + 1] -eq 0x45)) {
        throw "not a PE file: $path"
    }
    $coff = $eLfanew + 4
    $numSections = & $u16 ($coff + 2)
    $optSize = & $u16 ($coff + 16)
    $opt = $coff + 20
    $magic = & $u16 $opt
    if ($magic -eq 0x10B) { $ddOff = $opt + 96 } else { $ddOff = $opt + 112 }
    $rsrcRva = & $u32 ($ddOff + 16)
    if ($rsrcRva -eq 0) { return @() }

    $sections = @()
    $secOff = $opt + $optSize
    for ($i = 0; $i -lt $numSections; $i++) {
        $o = $secOff + $i * 40
        $sections += [pscustomobject]@{
            VA      = (& $u32 ($o + 12))
            RawSize = (& $u32 ($o + 16))
            RawPtr  = (& $u32 ($o + 20))
        }
    }

    $rva2off = {
        param($rva)
        foreach ($s in $sections) {
            if ($rva -ge $s.VA -and $rva -lt ($s.VA + $s.RawSize)) {
                return [int]($s.RawPtr + ($rva - $s.VA))
            }
        }
        throw ("RVA not mapped: 0x{0:x}" -f $rva)
    }

    $base = & $rva2off $rsrcRva
    $found = New-Object System.Collections.ArrayList

    $walk = $null
    $walk = {
        param([int]$off, [string[]]$tp)
        $nNamed = & $u16 ($off + 12)
        $nId = & $u16 ($off + 14)
        for ($i = 0; $i -lt ($nNamed + $nId); $i++) {
            $e = $off + 16 + $i * 8
            $nameId = & $u32 $e
            $target = & $u32 ($e + 4)
            if (($nameId -band 0x80000000) -ne 0) { $nm = 'str' } else { $nm = [string]$nameId }
            $tOff = $base + ($target -band 0x7FFFFFFF)
            if (($target -band 0x80000000) -ne 0) {
                & $walk $tOff ($tp + $nm)
            }
            else {
                $rva = & $u32 $tOff
                $size = & $u32 ($tOff + 4)
                $blobOff = & $rva2off $rva
                [void]$found.Add([pscustomobject]@{
                        Path = ($tp + $nm); Size = $size; Off = $blobOff
                    })
            }
        }
    }
    & $walk $base @()

    $sha = [System.Security.Cryptography.SHA256]::Create()
    $out = @()
    foreach ($item in $found) {
        if ($item.Path.Count -lt 1 -or $item.Path[0] -ne '10') { continue }   # RT_RCDATA
        $hex = [System.BitConverter]::ToString($sha.ComputeHash($bytes, $item.Off, $item.Size)).Replace('-', '').ToLower()
        $nm = '?'
        if ($item.Path.Count -gt 1) { $nm = $item.Path[1] }
        $out += [pscustomobject]@{ Name = $nm; Size = $item.Size; Sha256 = $hex }
    }
    $sha.Dispose()
    return $out
}

function Test-EmbeddedDll([string]$exeFile, [string]$dllFile) {
    if (-not (Test-Path -LiteralPath $exeFile)) { Fail "missing file: $exeFile" }
    $dllHash = (Get-FileHash -LiteralPath $dllFile -Algorithm SHA256).Hash.ToLower()
    $rows = @(Get-PeRcData $exeFile)
    if ($rows.Count -eq 0) { Fail "no RCDATA payload found in $exeFile" }
    $hit = @($rows | Where-Object { $_.Sha256 -eq $dllHash })
    if ($hit.Count -eq 0) {
        Write-Host '  RCDATA payloads found inside the exe:' -ForegroundColor Yellow
        $rows | ForEach-Object { Write-Host ("    name={0} size={1} sha256={2}" -f $_.Name, $_.Size, $_.Sha256) -ForegroundColor Yellow }
        Fail "the DLL bytes inside $exeFile are NOT the signed DLL (dll sha256=$dllHash). The exe was linked before the DLL was signed."
    }
    Write-Ok "embedded DLL matches signed DLL (sha256=$dllHash)"
}

function Test-Signature([string]$file) {
    $name = [System.IO.Path]::GetFileName($file)
    $sig = Get-AuthenticodeSignature -LiteralPath $file
    if ($null -eq $sig.SignerCertificate) { Fail "file is not signed: $file" }
    $subject = $sig.SignerCertificate.Subject
    $isTest = $subject -match 'TEST'

    if ($sig.Status -ne 'Valid') {
        if ($isTest) {
            Write-Host "  [WARN] $name is signed with a TEST cert (status=$($sig.Status))." -ForegroundColor Yellow
            Write-Host '         A self-signed cert is NOT trusted by Smart App Control - expected.' -ForegroundColor Yellow
            return
        }
        $msg = $sig.StatusMessage
        if (-not $msg) { $msg = '' }
        Fail "signature status=$($sig.Status) on $file $msg"
    }

    & $script:signTool verify /pa /all /q $file
    if ($LASTEXITCODE -ne 0) {
        if ($isTest) {
            Write-Host "  [WARN] $name chain is not publicly trusted (test cert)." -ForegroundColor Yellow
            return
        }
        Fail "chain verify failed: $file"
    }
    Write-Ok "verified $name [$subject]"
    if ($isTest) {
        Write-Host '  [WARN] this is a TEST certificate - do NOT distribute this build' -ForegroundColor Yellow
    }
}

# ----------------------------------------------------------------------------

$script:signTool = Get-SignToolPath
Write-Step "signtool: $script:signTool"

if ($Action -eq 'sign') {
    if (-not $SubjectName -and -not $Thumbprint -and -not $PfxPath) {
        $cfg = Get-OneTimeConfig
        if ($cfg) {
            if ($cfg.subjectName) { $SubjectName = $cfg.subjectName }
            if ($cfg.thumbprint) { $Thumbprint = $cfg.thumbprint }
            if ($cfg.pfxPath) { $PfxPath = $cfg.pfxPath }
            if ($cfg.pfxPassword) { $PfxPassword = $cfg.pfxPassword }
            if ($cfg.timestampUrl) { $TimestampUrl = $cfg.timestampUrl }
        }
    }
    if (-not $TimestampUrl) { $TimestampUrl = 'http://timestamp.digicert.com' }

    if ($Target -eq 'dll' -or $Target -eq 'all') { Invoke-SignFile (Get-TargetFile 'dll') }
    if ($Target -eq 'exe' -or $Target -eq 'all') {
        $exe = Get-TargetFile 'exe'
        if (Test-Path -LiteralPath $exe) {
            Invoke-SignFile $exe
            Test-EmbeddedDll $exe (Get-TargetFile 'dll')
            Test-Signature $exe
        }
        elseif ($Target -eq 'exe') {
            Fail "missing file: $exe"
        }
    }
    if ($Target -eq 'dll') { Test-Signature (Get-TargetFile 'dll') }
    Write-Host ''
    Write-Ok 'signing pipeline finished'
    exit 0
}

# verify only
$files = @()
if ($Target -eq 'dll' -or $Target -eq 'all') { $files += Get-TargetFile 'dll' }
if ($Target -eq 'exe' -or $Target -eq 'all') { $files += Get-TargetFile 'exe' }
foreach ($f in $files) { Test-Signature $f }
if ($Target -eq 'exe' -or $Target -eq 'all') {
    Test-EmbeddedDll (Get-TargetFile 'exe') (Get-TargetFile 'dll')
}
Write-Ok 'verification passed'
exit 0
