param([Parameter(Mandatory)][string]$Directory,[Parameter(Mandatory)][string]$Pins,
      [switch]$EmitSignedReceipt)
$ErrorActionPreference='Stop'
$expected=@('StillDock.exe.gpg','StillDockVideo.exe.gpg','StillDockCheckout.dll.gpg','skiko-windows-x64.dll.gpg',
            'jnidispatch-x86.dll.gpg','jnidispatch-x64.dll.gpg','jnidispatch-arm64.dll.gpg')
$map=Get-Content -LiteralPath $Pins -Raw | ConvertFrom-Json -AsHashtable
if ($map.stage -cne 'Inner' -or $map.approved -ne $true -or $map.ciphertext.Count -ne 7) { throw 'Missing approved Inner ciphertext pin inventory.' }
$files=@(Get-ChildItem -LiteralPath $Directory -Force)
if ($files.Count -ne $expected.Count) { throw 'Unexpected encrypted stage inventory.' }
$receipt=[ordered]@{}
foreach ($name in $expected) {
  $f=@($files | Where-Object Name -CEQ $name)
  $hash=$map.ciphertext[$name]
  if ($f.Count -ne 1 -or $f[0].PSIsContainer -or ($f[0].Attributes -band [IO.FileAttributes]::ReparsePoint) -or $hash -cnotmatch '^[0-9a-f]{64}$') { throw 'Wrong encrypted name or pin format.' }
  $actual=(Get-FileHash -LiteralPath $f[0].FullName).Hash.ToLowerInvariant()
  if (-not $EmitSignedReceipt -and $actual -cne $hash) { throw 'Encrypted input digest mismatch.' }
  $receipt[$name]=$actual
}
if ($EmitSignedReceipt) { @{stage='Inner';signedCiphertext=$receipt} | ConvertTo-Json -Depth 4 -Compress }
else { Write-Output 'Seven exact approved Inner ciphertext digests verified.' }
