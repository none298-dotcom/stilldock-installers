[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputDirectory)
$ErrorActionPreference='Stop'
if (-not $IsWindows -or $env:CI -ne 'true') { throw 'Use the isolated native Windows test runner.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Use new private capture scratch.' }
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SdNativeCapture {
  [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)]
  public struct Mode {
    [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string DeviceName;
    public short SpecVersion, DriverVersion, Size, DriverExtra;
    public int Fields;
    public int PositionX, PositionY; public uint Orientation, FixedOutput;
    public short Color, Duplex, YResolution, TTOption, Collate;
    [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string FormName;
    public short LogPixels;
    public int BitsPerPel, Width, Height, DisplayFlags, Frequency, ICMMethod, ICMIntent, MediaType, DitherType, Reserved1, Reserved2, WidthMm, HeightMm;
  }
  [StructLayout(LayoutKind.Sequential)]
  public struct Rect { public int X,Y,W,H; }
  [StructLayout(LayoutKind.Sequential)]
  public struct Pt { public int X,Y; }
  [DllImport("user32.dll",CharSet=CharSet.Unicode,EntryPoint="EnumDisplaySettingsW")]
  public static extern bool EnumDisplaySettings(string dev,int index,ref Mode mode);
  [DllImport("user32.dll",CharSet=CharSet.Unicode,EntryPoint="ChangeDisplaySettingsW")]
  public static extern int ChangeDisplaySettings(ref Mode mode,uint flags);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out Rect rect);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h,ref Pt point);
  [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h,int flag);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Pt p);
  [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h,uint flags);
  public static Mode NewMode() {
    Mode mode=new Mode();mode.Size=(short)Marshal.SizeOf(typeof(Mode));return mode;
  }
  public static Rect ClientScreen(IntPtr h) {
    Rect result;
    if(!GetClientRect(h,out result)) throw new Exception("Cannot resolve client geometry.");
    var origin=new Pt();
    if(!ClientToScreen(h,ref origin)) throw new Exception("Cannot resolve on-screen app geometry.");
    result.X=origin.X;result.Y=origin.Y;return result;
  }
  public static bool Covered(Rect r,IntPtr h) {
    int[] fractions={1,3,5,7};
    foreach(int dy in fractions) foreach(int dx in fractions) {
      var p=new Pt{X=r.X+r.W*dx/8,Y=r.Y+r.H*dy/8};
      if (GetAncestor(WindowFromPoint(p),2)!=h) return false;
    }
    return true;
  }
}
'@
$null=[SdNativeCapture]::SetProcessDpiAwarenessContext([IntPtr](-4))
# Match the successful Windows-latest TLV artwork route. Win32 mode enumeration
# is only optional restoration data and must not block observing actual pixels.
$original=[SdNativeCapture]::NewMode()
$originalKnown=[SdNativeCapture]::EnumDisplaySettings($null,-1,[ref]$original)
$preWidth=[SdNativeCapture]::GetSystemMetrics(0)
$preHeight=[SdNativeCapture]::GetSystemMetrics(1)
$modeChanged=$false
$work=(New-Item -ItemType Directory -Path $OutputDirectory).FullName
$rules=[Collections.Generic.List[string]]::new()
$launched=$null
try {
  # Match TLV native art path; actual geometry, foreground and rendered pixels remain required.
  try {
    if (Get-Command Set-DisplayResolution -ErrorAction SilentlyContinue) {
      Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop | Out-Null
      $modeChanged=$true
    }
  } catch { Write-Output 'Display helper unavailable for this session; checking physical bounds without adjustment.' }
  $displayWidth=[SdNativeCapture]::GetSystemMetrics(0)
  $displayHeight=[SdNativeCapture]::GetSystemMetrics(1)
  $screen=[Windows.Forms.Screen]::PrimaryScreen
  if (-not [Environment]::UserInteractive -or -not $screen -or
      $displayWidth -lt 1366 -or $displayHeight -lt 820 -or
      $screen.Bounds.Width -lt 1366 -or $screen.Bounds.Height -lt 820) {
    throw "Insufficient interactive native display after tested display helper: ${displayWidth}x${displayHeight}; no altered pixels accepted."
  }
  Write-Output "Native primary display ${displayWidth}x${displayHeight}; awaiting genuine app client render."
  $url='https://stilldock.com/ms-review/windows/1.0.0/259df30935d4/StillDock-Setup.exe'
  $sha='259df30935d43e0ac5b7bcc95a59bb4cc9e07ee1ee0c8c360a55f77faab4eedc'
  $installer=Join-Path $work 'StillDock-Setup.exe'
  & curl.exe --fail --silent --show-error --proto '=https' --max-time 270 --max-filesize 185343800 -o $installer $url
  if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $installer).Length -ne 185343800 -or (Get-FileHash -LiteralPath $installer).Hash -ine $sha) { throw 'R2 did not deliver the exact verified signed x64 installer.' }
  $signature=Get-AuthenticodeSignature -LiteralPath $installer
  if ($signature.Status -ne 'Valid' -or $null -eq $signature.TimeStamperCertificate -or $signature.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false) -cne 'Little Bird Trading LLC') { throw 'Unexpected installer Authenticode identity.' }
  $install=Join-Path $env:LOCALAPPDATA StillDock
  if (Test-Path -LiteralPath $install) { throw 'Runner is not a clean Windows install.' }
  function Disable-Program-Network([string]$path) {
    $rule='SD-capture-offline-' + [Guid]::NewGuid().ToString('N')
    $rules.Add($rule)
    New-NetFirewallRule -Name $rule -DisplayName $rule -Direction Outbound -Action Block -Program $path | Out-Null
  }
  Disable-Program-Network $installer
  $quiet=Start-Process -FilePath $installer -ArgumentList '/quiet /norestart' -Wait -PassThru
  if ($quiet.ExitCode -ne 0) { throw 'Exact installer failed offline quiet installation.' }
  $launcher=Join-Path $install 'StillDock.exe'
  $cfg=Join-Path $install 'app/StillDock.cfg'
  if (-not (Test-Path -LiteralPath $launcher) -or -not (Select-String -LiteralPath $cfg -SimpleMatch 'stilldock.channel=store' -Quiet)) { throw 'Not the exact installed Store launcher.' }
  foreach ($p in (Get-ChildItem -LiteralPath $install -Recurse -File -Include *.exe)) { Disable-Program-Network $p.FullName }
  $launched=Start-Process -FilePath $launcher -PassThru
  $limit=[DateTime]::UtcNow.AddSeconds(100)
  $output=Join-Path $work 'StillDock-Windows-en-US-Welcome.png'
  $evidence=$null
  do {
    Start-Sleep -Seconds 2
    $shown=Get-Process -Name StillDock -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -ceq 'Still Dock' -and $_.MainWindowHandle -ne 0 -and $_.Path -ieq $launcher } | Select-Object -First 1
    if (-not $shown) { continue }
    $handle=$shown.MainWindowHandle
    $null=[SdNativeCapture]::ShowWindowAsync($handle,3)
    $null=[SdNativeCapture]::SetForegroundWindow($handle)
    Start-Sleep -Milliseconds 900
    $rect=[SdNativeCapture]::ClientScreen($handle)
    if ($rect.W -lt 1366 -or $rect.H -lt 768 -or $rect.X -lt 0 -or $rect.Y -lt 0 -or
        $rect.X+$rect.W -gt [SdNativeCapture]::GetSystemMetrics(0) -or $rect.Y+$rect.H -gt [SdNativeCapture]::GetSystemMetrics(1) -or
        [SdNativeCapture]::GetForegroundWindow() -ne $handle -or -not [SdNativeCapture]::Covered($rect,$handle)) { continue }
    $img=[Drawing.Bitmap]::new($rect.W,$rect.H,[Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g=$null
    try {
      $g=[Drawing.Graphics]::FromImage($img)
      $g.CopyFromScreen($rect.X,$rect.Y,0,0,[Drawing.Size]::new($rect.W,$rect.H),[Drawing.CopyPixelOperation]::SourceCopy)
      $colors=[Collections.Generic.HashSet[int]]::new()
      for ($y=20;$y -lt $rect.H-20;$y+=6) {
        for ($x=20;$x -lt $rect.W-20;$x+=6) { $null=$colors.Add($img.GetPixel($x,$y).ToArgb()) }
      }
      if ($colors.Count -lt 18) { continue } # Reject a titled but unpainted/blank app surface.
      $img.Save($output,[Drawing.Imaging.ImageFormat]::Png)
      $evidence=[ordered]@{sourceSha256=$sha;sourceUrl=$url;locale='en-US pending visual inspection';width=$rect.W;height=$rect.H;png=(Split-Path -Leaf $output);sha256=(Get-FileHash -LiteralPath $output).Hash.ToLowerInvariant();capture='native actual Windows client pixels; not mocked/rescaled';network='app executables blocked';status='candidate only, requires visual and listing approval'}
    } finally { if ($g) {$g.Dispose()};$img.Dispose() }
    if ($evidence) { break }
  } while ([DateTime]::UtcNow -lt $limit)
  if (-not $evidence) { throw 'No fully visible, nonblank, native 1366x768 app window verified without a live account; no capture produced.' }
  $evidence | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $work 'capture-receipt.json') -Encoding utf8
  Remove-Item -LiteralPath $installer -Force
} finally {
  if ($launched) { Get-Process -Name StillDock -ErrorAction SilentlyContinue | Where-Object Path -IEQ $launcher | Stop-Process -Force -ErrorAction SilentlyContinue }
  foreach ($rule in $rules) { Remove-NetFirewallRule -Name $rule -ErrorAction SilentlyContinue }
  if ($modeChanged -and $originalKnown) { $null=[SdNativeCapture]::ChangeDisplaySettings([ref]$original,0) }
  elseif ($modeChanged -and $preWidth -gt 0 -and $preHeight -gt 0) {
    try { Set-DisplayResolution -Width $preWidth -Height $preHeight -Force -ErrorAction Stop | Out-Null }
    catch { Write-Output 'Disposable Windows display restore unavailable.' }
  }
}
