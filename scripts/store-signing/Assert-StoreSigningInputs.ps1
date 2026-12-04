param(
 [Parameter(Mandatory)][ValidateSet('Inner','CheckoutHost','Outer')][string]$Stage,
 [Parameter(Mandatory)][ValidateSet('Before','After')][string]$Phase,
 [Parameter(Mandatory)][string]$Directory,
 [Parameter(Mandatory)][string]$Pins
)
$ErrorActionPreference='Stop'
$sets=@{
 Inner=@('StillDock.exe','StillDockVideo.exe','StillDockCheckout.dll','skiko-windows-x64.dll','jnidispatch-x86.dll','jnidispatch-x64.dll','jnidispatch-arm64.dll')
 CheckoutHost=@('StillDockCheckout.exe')
 Outer=@('StillDock-Setup.exe')
}
$expected=$sets[$Stage]
$map=Get-Content -LiteralPath $Pins -Raw | ConvertFrom-Json -AsHashtable
if ([string]$map.source -cnotmatch '^[a-f0-9]{40}$') { throw 'Source pin mismatch' }
$wanted=$map.files
if (-not $wanted -or $wanted.Count -ne $expected.Count) { throw 'Wrong pin inventory' }
$files=@(Get-ChildItem -LiteralPath $Directory -Force)
if ($files.Count -ne $expected.Count) { throw 'Wrong file inventory' }
foreach ($e in $expected) {
 if (-not $wanted.Contains($e) -or [string]$wanted[$e] -cnotmatch '^[A-Fa-f0-9]{64}$') { throw "Missing digest for $e" }
 $f=@($files | Where-Object Name -CEQ $e)
 if ($f.Count -ne 1 -or $f[0].PSIsContainer -or ($f[0].Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Unexpected path for $e" }
 $hash=(Get-FileHash -LiteralPath $f[0].FullName -Algorithm SHA256).Hash
 if ($Phase -eq 'Before') {
   if ($hash -cne $wanted[$e].ToUpperInvariant()) { throw "Wrong unsigned digest for $e" }
 } else {
   if ($hash -ceq $wanted[$e].ToUpperInvariant()) { throw "File was not changed by signing: $e" }
   $sig=Get-AuthenticodeSignature -LiteralPath $f[0].FullName
   if ($sig.Status -ne 'Valid' -or $null -eq $sig.SignerCertificate -or $null -eq $sig.TimeStamperCertificate) { throw "Invalid or untimestamped signature: $e" }
   if ($sig.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false) -cne 'Little Bird Trading LLC') { throw "Wrong publisher: $e" }
 }
 Write-Output "$Stage $Phase $e $hash"
}
