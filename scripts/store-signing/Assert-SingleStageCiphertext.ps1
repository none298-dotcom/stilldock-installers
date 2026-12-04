param([Parameter(Mandatory)][string]$Directory,[Parameter(Mandatory)][string]$Pins,
      [Parameter(Mandatory)][ValidateSet('CheckoutHost','Outer')][string]$Stage,
      [switch]$EmitSignedReceipt)
$ErrorActionPreference='Stop'
$name=if ($Stage -ceq 'CheckoutHost') {'StillDockCheckout.exe.gpg'} else {'StillDock-Setup.exe.gpg'}
$map=Get-Content -LiteralPath $Pins -Raw | ConvertFrom-Json -AsHashtable
if ($map.stage -cne $Stage -or $map.approved -ne $true -or $map.ciphertext.Count -ne 1) { throw 'Missing approved exact single-file ciphertext pin.' }
$files=@(Get-ChildItem -LiteralPath $Directory -Force)
if ($files.Count -ne 1 -or $files[0].Name -cne $name -or $files[0].PSIsContainer -or ($files[0].Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected one-file stage inventory.' }
$pin=$map.ciphertext[$name]
if ($pin -cnotmatch '^[0-9a-f]{64}$') { throw 'Wrong encrypted name or pin format.' }
$actual=(Get-FileHash -LiteralPath $files[0].FullName).Hash.ToLowerInvariant()
if (-not $EmitSignedReceipt -and $actual -cne $pin) { throw 'Encrypted digest mismatch.' }
if ($EmitSignedReceipt) {
  $receipt=[ordered]@{}; $receipt[$name]=$actual
  @{stage=$Stage;signedCiphertext=$receipt} | ConvertTo-Json -Depth 4 -Compress
} else { Write-Output "Exact single $Stage ciphertext digest verified." }
