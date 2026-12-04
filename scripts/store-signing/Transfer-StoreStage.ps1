param(
 [Parameter(Mandatory)][ValidateSet('Encrypt','Decrypt')][string]$Mode,
 [Parameter(Mandatory)][ValidateSet('Inner','CheckoutHost','Outer')][string]$Stage,
 [Parameter(Mandatory)][string]$InputDirectory,
 [Parameter(Mandatory)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
if ([string]::IsNullOrWhiteSpace($env:SD_ARTIFACT_PASS) -or $env:SD_ARTIFACT_PASS -match '[\r\n]') { throw 'Existing artifact encryption secret unavailable' }
$stages=@{
 Inner=@('StillDock.exe','StillDockVideo.exe','StillDockCheckout.dll','skiko-windows-x64.dll','jnidispatch-x86.dll','jnidispatch-x64.dll','jnidispatch-arm64.dll')
 CheckoutHost=@('StillDockCheckout.exe')
 Outer=@('StillDock-Setup.exe')
}
$inSuffix=if ($Mode -eq 'Decrypt') { '.gpg' } else { '' }
$outSuffix=if ($Mode -eq 'Encrypt') { '.gpg' } else { '' }
$expected=$stages[$Stage]
$files=@(Get-ChildItem -LiteralPath $InputDirectory -Force)
if ($files.Count -ne $expected.Count) { throw 'Wrong artifact inventory' }
foreach ($leaf in $expected) {
 $entry=@($files | Where-Object Name -CEQ "$leaf$inSuffix")
 if ($entry.Count -ne 1 -or $entry[0].PSIsContainer -or ($entry[0].Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Invalid exact input name for $leaf" }
}
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Stage destination must not exist' }
$null=New-Item -Path $OutputDirectory -ItemType Directory
try {
 foreach ($leaf in $expected) {
   $src=(Resolve-Path -LiteralPath (Join-Path $InputDirectory "$leaf$inSuffix")).Path
   $dst=Join-Path (Resolve-Path -LiteralPath $OutputDirectory).Path "$leaf$outSuffix"
   [string[]]$cmd=if ($Mode -eq 'Encrypt') { @('--symmetric','--cipher-algo','AES256') } else { @('--decrypt') }
   # Match the producer's exact UTF-8, no BOM, single LF byte. PowerShell's
   # native string pipeline writes CRLF on Windows; GPG includes CR in the key.
   $utf8=[Text.UTF8Encoding]::new($false,$true)
   $psi=[Diagnostics.ProcessStartInfo]::new('gpg')
   $psi.UseShellExecute=$false
   $psi.RedirectStandardInput=$true
   $psi.StandardInputEncoding=$utf8
   $null=$psi.Environment.Remove('SD_ARTIFACT_PASS')
   $argv=@('--batch','--quiet','--no-tty','--pinentry-mode','loopback','--passphrase-fd','0','--output',$dst)+$cmd+@('--',$src)
   foreach ($arg in $argv) { $psi.ArgumentList.Add($arg) }
   $process=[Diagnostics.Process]::Start($psi)
   try {
     $payload=$utf8.GetBytes($env:SD_ARTIFACT_PASS + [char]10)
     try {
       $stream=$process.StandardInput.BaseStream
       $stream.Write($payload,0,$payload.Length)
       $stream.Flush()
     } finally {
       [Array]::Clear($payload,0,$payload.Length)
       $process.StandardInput.Close()
     }
     $process.WaitForExit()
     if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $dst -PathType Leaf)) { throw "Encrypted stage transfer failed for $leaf" }
   } finally { $process.Dispose() }
 }
} catch {
 Remove-Item -LiteralPath $OutputDirectory -Recurse -Force
 throw
}
