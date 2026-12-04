param([Parameter(Mandatory)][ValidateSet('Inner','CheckoutHost','Outer','Verify')][string]$Stage,
      [Parameter(Mandatory)][string]$PlanFile,
      [Parameter(Mandatory)][string]$Scratch)
$ErrorActionPreference='Stop'
$contract=Join-Path $PSScriptRoot 'contract.py'
& python $contract plan $Stage $PlanFile
if ($LASTEXITCODE -ne 0) { throw 'No reviewed applicable producer plan.' }
$p=Get-Content -LiteralPath $PlanFile -Raw | ConvertFrom-Json -AsHashtable
if (-not $IsWindows -or $env:GITHUB_REPOSITORY -cne 'none298-dotcom/stilldock-installers' -or $env:GITHUB_REF -cne 'refs/heads/main') {
  throw 'This is a production-preflight path, not a pull request or test path.'
}
if (Test-Path -LiteralPath $Scratch) { throw 'The isolated review directory must not exist.' }
$null=New-Item -ItemType Directory -Path $Scratch
foreach ($key in $p.upstream.Keys) {
  $pin=$p.upstream[$key]
  $repo=$env:GITHUB_REPOSITORY
  $json=& gh api "repos/$repo/actions/runs/$($pin.run)"
  if ($LASTEXITCODE -ne 0) { throw 'Could not verify predecessor provenance.' }
  $actual=$json | ConvertFrom-Json -AsHashtable
  if ($actual.id -ne $pin.run -or $actual.workflow_id -ne $pin.workflow -or
      $actual.head_sha -cne $pin.commit -or $actual.head_branch -cne 'main' -or
      $actual.conclusion -cne 'success' -or $actual.repository.full_name -cne $repo) {
    throw 'Predecessor run mismatch.'
  }
  $artifact=if ($key -ceq 'Image') { 'stilldock-store-exact-Inner-image' } else { "stilldock-store-exact-$key-signed" }
  $output=Join-Path $Scratch $key
  & gh run download $pin.run --repo $repo --name $artifact --dir $output
  if ($LASTEXITCODE -ne 0) { throw 'Exact encrypted predecessor unavailable.' }
  & python $contract predecessor $Stage $key $PlanFile $output
  if ($LASTEXITCODE -ne 0) { throw 'Encrypted predecessor did not match the reviewed plan.' }
}
Write-Output 'Reviewed stage contract and ciphertext provenance verified. No decryption, signing, package output, publication, or Store action.'
