[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputDirectory,[ValidateSet("pilot","A","B","C")][string]$Batch="pilot")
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
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags,uint dx,uint dy,uint data,UIntPtr extra);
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
$cfgBytes=$null
$originalOptions=$env:JAVA_TOOL_OPTIONS
$originalAppData=$env:APPDATA
function Stop-ExactLocaleLauncher([string]$path,[DateTime]$launchTime,[string]$tag) {
  $notBefore=$launchTime.AddSeconds(-1)
  $deadline=[DateTime]::UtcNow.AddSeconds(19)
  $quiet=0
  do {
    $matches=@(Get-Process -Name StillDock -ErrorAction SilentlyContinue | Where-Object { $_.Path -ieq $path })
    if (!$matches.Count) {
      $quiet++
      if ($quiet -ge 3) { return }
    } else {
      $quiet=0
      foreach ($candidate in $matches) {
        if ($candidate.StartTime.ToUniversalTime() -lt $notBefore) { throw "Found preexisting launcher for $tag; do not terminate it." }
        $current=Get-Process -Id $candidate.Id -ErrorAction SilentlyContinue
        if ($current -and $current.Path -ieq $path -and $current.StartTime -eq $candidate.StartTime) {
          & taskkill.exe /PID $candidate.Id /T /F 2>&1 | Out-Null
        }
      }
    }
    Start-Sleep -Milliseconds 450
  } while ([DateTime]::UtcNow -lt $deadline)
  throw "Owned locale launcher did not cleanly exit: $tag."
}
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
  $url='https://stilldock.com/ms-review/windows/1.0.0/fcffd672457d/StillDock-Setup.exe'
  $sha='fcffd672457d8bb43b0e9ce5d444e7f5517ce06f540afa4c8354f3c248065f5f'
  $installer=Join-Path $work 'StillDock-Setup.exe'
  & curl.exe --fail --silent --show-error --proto '=https' --max-time 270 --max-filesize 185413432 -o $installer $url
  if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $installer).Length -ne 185413432 -or (Get-FileHash -LiteralPath $installer).Hash -ine $sha) { throw 'R2 did not deliver the exact verified signed x64 installer.' }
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
  $cfgBytes=[IO.File]::ReadAllBytes($cfg)
  $cfgText=[IO.File]::ReadAllText($cfg)
  $cfgSha=(Get-FileHash -LiteralPath $cfg).Hash
  if ([regex]::Matches($cfgText,'(?m)^\[JavaOptions\]\r?$').Count -ne 1) { throw 'Expected one installed jpackage JavaOptions section.' }
  foreach ($p in (Get-ChildItem -LiteralPath $install -Recurse -File -Include *.exe)) { Disable-Program-Network $p.FullName }
  $localeMap=[ordered]@{
    'en-US'='en US'; 'ar-SA'='ar SA'; 'da-DK'='da DK'; 'de-DE'='de DE';
    'es-ES'='es ES'; 'es-MX'='es MX'; 'fi-FI'='fi FI'; 'fr-FR'='fr FR';
    'he-IL'='he IL'; 'hi-IN'='hi IN'; 'id-ID'='id ID'; 'it-IT'='it IT';
    'ja-JP'='ja JP'; 'ko-KR'='ko KR'; 'nb-NO'='nb NO'; 'nl-NL'='nl NL';
    'pl-PL'='pl PL'; 'pt-BR'='pt BR'; 'pt-PT'='pt PT'; 'ru-RU'='ru RU';
    'sv-SE'='sv SE'; 'th-TH'='th TH'; 'tr-TR'='tr TR'; 'vi-VN'='vi VN';
    'zh-CN'='zh CN Hans'; 'zh-TW'='zh TW Hant'
  }
  $sets=@{
    pilot=@('en-US','ar-SA','de-DE','ja-JP');
    A=@('da-DK','es-ES','es-MX','fi-FI','fr-FR','he-IL','hi-IN','id-ID');
    B=@('it-IT','ko-KR','nb-NO','nl-NL','pl-PL','pt-BR','pt-PT');
    C=@('ru-RU','sv-SE','th-TH','tr-TR','vi-VN','zh-CN','zh-TW')
  }
  $tags=$sets[$Batch]
  $localeAliases=@{'es-ES'='es';'es-MX'='es-MX';'pt-BR'='pt-BR';'pt-PT'='pt-PT';'zh-CN'='zh-Hans';'zh-TW'='zh-Hant'}
  $anchors=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'anchors-sha256.json') -Raw | ConvertFrom-Json -AsHashtable
  $probe=Join-Path $PSScriptRoot 'probe-localized-jab.py'
  $bridge=Join-Path $env:JAVA_HOME 'bin/WindowsAccessBridge-64.dll'
  if (-not (Test-Path -LiteralPath $bridge -PathType Leaf)) { throw 'Exact test JDK Java Access Bridge unavailable.' }
  $jabSwitch=Join-Path $env:JAVA_HOME 'bin/jabswitch.exe'
  if (Test-Path -LiteralPath $jabSwitch -PathType Leaf) { & $jabSwitch -enable | Out-Null }
  function Find-ExactWindow {
    $deadline=[DateTime]::UtcNow.AddSeconds(65)
    do {
      Start-Sleep -Milliseconds 600
      $windows=@(Get-Process -Name StillDock -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -ceq 'Still Dock' -and $_.MainWindowHandle -ne 0 -and $_.Path -ieq $launcher })
      if ($windows.Count -ne 1) { continue }
      $shown=$windows[0];$handle=$shown.MainWindowHandle
      $null=[SdNativeCapture]::ShowWindowAsync($handle,3)
      $null=[SdNativeCapture]::SetForegroundWindow($handle)
      Start-Sleep -Milliseconds 900
      $r=[SdNativeCapture]::ClientScreen($handle)
      if ($r.W -ge 1366 -and $r.H -ge 768 -and $r.X -ge 0 -and $r.Y -ge 0 -and $r.X+$r.W -le $displayWidth -and $r.Y+$r.H -le $displayHeight -and [SdNativeCapture]::GetForegroundWindow() -eq $handle -and [SdNativeCapture]::Covered($r,$handle)) {
        return @{handle=$handle; pid=$shown.Id; rect=$r}
      }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'No fully visible owned Windows app surface.'
  }
  function Get-NativeAnchor($win,[string]$key) {
    $r=$win.rect
    $data=@(& python $probe --bound-hwnd ($win.handle.ToInt64()) --bound-pid $win.pid --dll $bridge --title 'Still Dock' --settle-seconds 1.6 --rect ("sha:"+$words[$key]) 2>&1)
    $ok=$LASTEXITCODE -eq 0
    $match=@($data | ForEach-Object { [string]$_ } | Where-Object { $_.StartsWith('MATCHES=') })
    if (!$ok -or $match.Count -ne 1) {
      $safeReason=($data | ForEach-Object {[string]$_} | Where-Object { $_ -match 'does not recognise|no accessible context|no longer belongs' }) -join '; '
      throw "Installed native AX lacks exact localized key $tag/$key. $safeReason"
    }
    $nodes=@($match[0].Substring(8) | ConvertFrom-Json)
    $hit=@($nodes | Where-Object { $_.x -ge $r.X -and $_.y -ge $r.Y -and $_.x+$_.width -le $r.X+$r.W -and $_.y+$_.height -le $r.Y+$r.H } | Sort-Object -Property depth -Descending)
    if (!$hit.Count) { throw "Localized $tag/$key is not fully within the visible app." }
    return $hit[0]
  }
  function Click-ExactAnchor($win,[string]$key) {
    $hit=Get-NativeAnchor $win $key
    $point=[SdNativeCapture+Pt]::new()
    $point.X=$hit.x+[int]($hit.width/2)
    $point.Y=$hit.y+[int]($hit.height/2)
    if ([SdNativeCapture]::GetForegroundWindow() -ne $win.handle -or [SdNativeCapture]::GetAncestor([SdNativeCapture]::WindowFromPoint($point),2) -ne $win.handle) { throw 'Do not click outside the exact foreground app.' }
    $null=[SdNativeCapture]::SetCursorPos($point.X,$point.Y)
    [SdNativeCapture]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
    [SdNativeCapture]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 550
  }
  $receipts=[Collections.Generic.List[object]]::new()
  $failures=[Collections.Generic.List[string]]::new()
  function Write-Receipts {
    ConvertTo-Json -InputObject @($receipts.ToArray()) -Depth 4 | Set-Content -LiteralPath (Join-Path $work 'capture-receipt.json') -Encoding utf8
  }
  function Save-ExactScene($win,[string]$scene,[string]$key) {
    $hit=Get-NativeAnchor $win $key
    $r=$win.rect
    if ([SdNativeCapture]::GetForegroundWindow() -ne $win.handle -or -not [SdNativeCapture]::Covered($r,$win.handle)) { throw "Native scene is not unobstructed: $tag/$scene." }
    $file="StillDock-Windows-$tag-$scene.png";$output=Join-Path $work $file
    $img=[Drawing.Bitmap]::new($r.W,$r.H,[Drawing.Imaging.PixelFormat]::Format24bppRgb);$g=$null
    try {
      $g=[Drawing.Graphics]::FromImage($img)
      $g.CopyFromScreen($r.X,$r.Y,0,0,[Drawing.Size]::new($r.W,$r.H),[Drawing.CopyPixelOperation]::SourceCopy)
      $colors=[Collections.Generic.HashSet[int]]::new()
      for ($y=20;$y -lt $r.H-20;$y+=25) { for ($x=20;$x -lt $r.W-20;$x+=25) { $null=$colors.Add($img.GetPixel($x,$y).ToArgb()) } }
      if ($colors.Count -lt 18) { throw "No painted app scene $tag/$scene." }
      $img.Save($output,[Drawing.Imaging.ImageFormat]::Png)
    } finally { if($g){$g.Dispose()};$img.Dispose() }
    $receipts.Add([ordered]@{sourceSha256=$sha;locale=$tag;scene=$scene;width=$r.W;height=$r.H;png=$file;sha256=(Get-FileHash -LiteralPath $output).Hash.ToLowerInvariant();verifiedNativeAXAnchor=$key;anchorBounds=@($hit.x,$hit.y,$hit.width,$hit.height);demoData=$false;status='native candidate pending visual inspection'})
    Write-Receipts
    Write-Output "Native proof captured: $tag/$scene."
  }
  foreach ($tag in $tags) {
    $localeKey=if ($localeAliases.ContainsKey($tag)) {$localeAliases[$tag]} else {($tag -split '-')[0]}
    $words=$anchors[$localeKey]
    if (!$words) { throw "Unknown exact locale $tag." }
    $settings=$localeMap[$tag] -split ' '
    $properties=@(
      "-Duser.language=$($settings[0])","-Duser.country=$($settings[1])",
      "-Duser.language.display=$($settings[0])","-Duser.country.display=$($settings[1])",
      '-Djavax.accessibility.assistive_technologies=com.sun.java.accessibility.AccessBridge'
    )
    if ($settings.Count -gt 2) { $properties+=@("-Duser.script=$($settings[2])","-Duser.script.display=$($settings[2])") }
    $added=(($properties | ForEach-Object { "java-options=$_" }) -join "`r`n")
    # Child JVM of the exact signed launcher, with its original config restored per attempt.
    $configured=[regex]::Replace($cfgText,'(?m)^\[JavaOptions\]\r?$',"[JavaOptions]`r`n$added`r")
    $env:JAVA_TOOL_OPTIONS=$null
    $env:APPDATA=(New-Item -ItemType Directory -Path (Join-Path $work "profile-$tag")).FullName
    $launchTime=[DateTime]::UtcNow
    try {
      [IO.File]::WriteAllText($cfg,$configured,[Text.UTF8Encoding]::new($false))
      $launched=Start-Process -FilePath $launcher -PassThru
      $win=Find-ExactWindow
      Save-ExactScene $win 'Welcome' 'welcome_title'
      Click-ExactAnchor $win 'continue_pick_locks'
      Save-ExactScene $win 'DockLocks' 'locks_title'
      Click-ExactAnchor $win 'continue_key_guards'
      Save-ExactScene $win 'KeyGuards' 'keys_title'
      Click-ExactAnchor $win 'continue_keeping_still'
      Save-ExactScene $win 'Alerts' 'alerts_title'
      Click-ExactAnchor $win 'devices_maybe_later'
      Save-ExactScene $win 'AddDevices' 'devices_title'
      Click-ExactAnchor $win 'devices_maybe_later'
      Save-ExactScene $win 'LastQuestion' 'last_title'
      $localeReceipts=@($receipts | Where-Object { $_.locale -ceq $tag })
      if (@($localeReceipts.sha256 | Sort-Object -Unique).Count -ne 6) { throw "Duplicate or incomplete scenes in $tag." }
    } catch {
      $failures.Add("$tag - $($_.Exception.Message)")
      Write-Warning $failures[$failures.Count-1]
    } finally {
      [IO.File]::WriteAllBytes($cfg,$cfgBytes)
      if ((Get-FileHash -LiteralPath $cfg).Hash -cne $cfgSha) { throw 'Installed launcher config restoration failed.' }
      Stop-ExactLocaleLauncher $launcher $launchTime $tag
      $launched=$null
      Remove-Item -LiteralPath $env:APPDATA -Recurse -Force
    }
  }
  if ($failures.Count -or $receipts.Count -ne $tags.Count*6) { throw "Incomplete genuine capture. $($receipts.Count)/$($tags.Count*6); $($failures.Count) locale failures." }
  Remove-Item -LiteralPath $installer -Force
} finally {
  if ($cfgBytes) { [IO.File]::WriteAllBytes($cfg,$cfgBytes) }
  $env:APPDATA=$originalAppData
  $env:JAVA_TOOL_OPTIONS=$originalOptions
  if ($launched) { Get-Process -Name StillDock -ErrorAction SilentlyContinue | Where-Object Path -IEQ $launcher | Stop-Process -Force -ErrorAction SilentlyContinue }
  foreach ($rule in $rules) { Remove-NetFirewallRule -Name $rule -ErrorAction SilentlyContinue }
  if ($modeChanged -and $originalKnown) { $null=[SdNativeCapture]::ChangeDisplaySettings([ref]$original,0) }
  elseif ($modeChanged -and $preWidth -gt 0 -and $preHeight -gt 0) {
    try { Set-DisplayResolution -Width $preWidth -Height $preHeight -Force -ErrorAction Stop | Out-Null }
    catch { Write-Output 'Disposable Windows display restore unavailable.' }
  }
}
