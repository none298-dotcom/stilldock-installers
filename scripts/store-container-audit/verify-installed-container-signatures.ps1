param([Parameter(Mandatory)][string]$Install,
      [Parameter(Mandatory)][string]$Proof)
$ErrorActionPreference = 'Stop'
$work = Join-Path $env:RUNNER_TEMP ('sd-pes-' + [Guid]::NewGuid().ToString('N'))
$staging = Join-Path $work 'pe'
try {
    New-Item -ItemType Directory -Path $staging | Out-Null
    $helper = @(Get-ChildItem -LiteralPath $Install -Recurse -File -Filter StillDockCheckout.exe)
    if ($helper.Count -ne 1) { throw 'Expected exactly one installed Still Dock checkout helper.' }
    $bundle = Join-Path $Proof 'checkout-bundle-pes.json'
    $jars = Join-Path $Proof 'installed-jar-pes.json'
    & python (Join-Path $PSScriptRoot 'inventory_dotnet_bundle.py') $helper[0].FullName $bundle --extract $staging
    if ($LASTEXITCODE -ne 0) { throw 'Could not inventory the real installed .NET bundle.' }
    & python (Join-Path $PSScriptRoot 'scan-jar-pes.py') $Install $staging $jars
    if ($LASTEXITCODE -ne 0) { throw 'Could not inventory the real installed archive PE entries.' }
    $files = @(Get-ChildItem -LiteralPath $staging -File)
    if ($files.Count -lt 100) { throw 'Suspiciously few extracted PEs.' }
    $results = @($files | ForEach-Object {
        if ((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $_.BaseName) {
            throw 'A staging entry does not match its name/digest.'
        }
        $s = Get-AuthenticodeSignature -LiteralPath $_.FullName
        [pscustomobject]@{ sha256=$_.BaseName; status=[string]$s.Status; signer=$s.SignerCertificate.Subject; timestamped=[bool]$s.TimeStamperCertificate }
    })
    $results | ConvertTo-Json -Depth 3 -AsArray | Set-Content -Encoding utf8 (Join-Path $Proof 'installed-container-trust.json')
    $results | Group-Object status | ForEach-Object { Write-Host ("Count {0}: {1}" -f $_.Name,$_.Count) }
    # This is unsigned QA inventory, not a green release/signing assertion.
} finally {
    Remove-Item -LiteralPath $work -Force -Recurse -ErrorAction SilentlyContinue
}
