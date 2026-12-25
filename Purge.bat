@echo off
title Purge
set "PURGE_FILE=%~f0"
fltmc >nul 2>&1 && goto purge_run
if /i "%~1"=="/elevated" goto purge_noadmin
powershell -NoProfile -Command "try { Start-Process -FilePath $env:PURGE_FILE -ArgumentList '/elevated' -Verb RunAs -ErrorAction Stop } catch { exit 1 }" && exit /b
echo.
echo Purge needs admin rights, and Windows didn't get a Yes on the admin prompt.
echo Nothing was changed. Run Purge again and click Yes when Windows asks.
echo.
pause
exit /b 1
:purge_noadmin
echo.
echo Purge restarted itself to get admin rights, but it still doesn't have them.
echo Nothing was changed. Right-click Purge.bat and pick "Run as administrator".
echo.
pause
exit /b 1
:purge_run
echo Starting Purge. This can take up to a minute on a slow PC...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=Get-Content -LiteralPath $env:PURGE_FILE -Raw; $i=$s.IndexOf('#PS'+'START'); Invoke-Expression $s.Substring($i)"
echo.
pause
exit /b
#PSSTART
Add-Type -AssemblyName Microsoft.VisualBasic
# Purge.bat itself is never deleted, even when it runs from %TEMP% (Windows puts it there when you open it straight from a zip).
# Matched by name, size and time, since %TEMP% can be a short 8.3 path that doesn't look like the path Purge started from.
$self = Get-Item -LiteralPath $env:PURGE_FILE -Force -ErrorAction SilentlyContinue
function Test-Self($f) { $self -and $f.Name -eq $self.Name -and $f.Length -eq $self.Length -and $f.LastWriteTimeUtc -eq $self.LastWriteTimeUtc }
# Adds up a folder in one pass. Compiled, because a PowerShell loop over every file is very slow on older PCs.
# Junctions, symlinks and folders that can't be read are not followed, only counted as skipped.
$fast = $false
try {
  if (-not ('Purge.Walk' -as [type])) {
    Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
namespace Purge {
  public static class Walk {
    // Returns { bytes, files, newest change (UTC ticks), skipped } for files last changed and created before the given time.
    public static long[] Measure(string dir, DateTime before) {
      long bytes = 0, files = 0, newest = 0, skipped = 0;
      Stack<DirectoryInfo> stack = new Stack<DirectoryInfo>();
      stack.Push(new DirectoryInfo(dir));
      while (stack.Count > 0) {
        FileSystemInfo[] items;
        try { items = stack.Pop().GetFileSystemInfos(); } catch (Exception) { skipped++; continue; }
        foreach (FileSystemInfo i in items) {
          try {
            if ((i.Attributes & FileAttributes.ReparsePoint) != 0) { skipped++; continue; }
            DirectoryInfo d = i as DirectoryInfo;
            if (d != null) { stack.Push(d); continue; }
            if (i.LastWriteTime >= before || i.CreationTime >= before) continue;
            bytes += ((FileInfo)i).Length;
            files++;
            newest = Math.Max(newest, i.LastWriteTimeUtc.Ticks);
          } catch (Exception) { skipped++; }
        }
      }
      return new long[] { bytes, files, newest, skipped };
    }
  }
}
'@
  }
  $fast = $true
} catch { }
function Measure-Dir($dir, [datetime]$before = [datetime]::MaxValue) {
  # Bytes, Files, Newest (UTC ticks, 0 if there are no files) and Skipped for a folder. Uses a plain loop if the compiled one isn't available.
  if ($fast) { $r = [Purge.Walk]::Measure($dir, $before); return [pscustomobject]@{ Bytes = $r[0]; Files = $r[1]; Newest = $r[2]; Skipped = $r[3] } }
  $bytes = [long]0; $files = 0; $newest = [long]0; $skipped = 0
  $stack = New-Object System.Collections.Stack
  $stack.Push((New-Object System.IO.DirectoryInfo $dir))
  while ($stack.Count) {
    $d = $stack.Pop()
    try { $items = $d.GetFileSystemInfos() } catch { $skipped++; continue }
    foreach ($i in $items) {
      if ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) { $skipped++; continue }
      if ($i -is [IO.DirectoryInfo]) { $stack.Push($i); continue }
      if ($i.LastWriteTime -ge $before -or $i.CreationTime -ge $before) { continue }
      $bytes += $i.Length; $files++
      if ($i.LastWriteTimeUtc.Ticks -gt $newest) { $newest = $i.LastWriteTimeUtc.Ticks }
    }
  }
  [pscustomobject]@{ Bytes = $bytes; Files = $files; Newest = $newest; Skipped = $skipped }
}
function Get-SizeMB($path, [datetime]$before = [datetime]::MaxValue) { try { [math]::Round((Measure-Dir $path $before).Bytes / 1MB, 1) } catch { 0 } }
function Send-ToBin($path, $ui = 'OnlyErrorDialogs') { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($path, $ui, 'SendToRecycleBin') }
function Get-FreeGB($drive) { try { [math]::Round((New-Object System.IO.DriveInfo $drive).AvailableFreeSpace / 1GB, 2) } catch { 0 } }
function Test-Link($path) { try { [bool]((Get-Item -LiteralPath $path -Force -ErrorAction Stop).Attributes -band [IO.FileAttributes]::ReparsePoint) } catch { $true } }
function Test-Yes($answer) { "$answer" -match '^\s*y' }
function Get-Norm($text) { "$text".ToLower() -replace '[\s_-]', '' }
# What's being cleared right now, for the progress bar.
$clearing = @{ Name = ''; Files = 0; Bytes = [long]0; TotalMB = 0; Next = [datetime]::MinValue }
function Start-Clearing($name, $totalMB = 0) {
  $clearing.Name = $name; $clearing.Files = 0; $clearing.Bytes = [long]0; $clearing.TotalMB = $totalMB; $clearing.Next = [datetime]::MinValue
}
function Show-Clearing {
  # Updates at most twice a second, so it doesn't slow the clearing down.
  $clearing.Next = [datetime]::UtcNow.AddMilliseconds(500)
  $doneMB = $clearing.Bytes / 1MB
  $bar = @{ Activity = "Clearing $($clearing.Name)"; Status = "$($clearing.Files) files, $(Format-MB $doneMB)" }
  if ($clearing.TotalMB -gt 0) { $bar.Status += " of $(Format-MB $clearing.TotalMB)"; $bar.PercentComplete = [int][math]::Min(100, 100 * $doneMB / $clearing.TotalMB) }
  Write-Progress @bar
}
function Stop-Clearing { Write-Progress -Activity "Clearing $($clearing.Name)" -Completed }
function Clear-Folder($dir, [datetime]$before = [datetime]::MaxValue) {
  # Empties a folder without following junctions or symlinks (links are left alone).
  # With $before set, only files last changed and created before it go, plus old folders that end up empty.
  # Created counts too, because files unpacked by an installer keep an old "changed" date.
  Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue | ForEach-Object {
    if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
    if ($_.PSIsContainer) { $old = $_.LastWriteTime -lt $before -and $_.CreationTime -lt $before; Clear-Folder $_.FullName $before; if ($old) { try { [IO.Directory]::Delete($_.FullName, $false) } catch { } } }
    elseif ($_.LastWriteTime -lt $before -and $_.CreationTime -lt $before -and -not (Test-Self $_)) {
      $size = $_.Length
      Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
      $clearing.Files++; $clearing.Bytes += $size
      if ([datetime]::UtcNow -ge $clearing.Next) { Show-Clearing }
    }
  }
}
function Test-Empty($dir) {
  # True when a folder holds no files at all, only empty subfolders (or nothing). Links and unreadable folders count as not empty.
  $stack = New-Object System.Collections.Stack
  $stack.Push((New-Object System.IO.DirectoryInfo $dir))
  while ($stack.Count) {
    $d = $stack.Pop()
    try { $items = $d.GetFileSystemInfos() } catch { return $false }
    foreach ($i in $items) {
      if ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
      if ($i -is [IO.DirectoryInfo]) { $stack.Push($i) } else { return $false }
    }
  }
  $true
}
function Test-CompactOS {
  # True/false when Windows' own files are compressed with CompactOS, $null if unknown.
  # Reads compact's answer in English, otherwise compares size on disk with real size for a few big system files, so it works in any language.
  param($queryText)
  if ($queryText -match 'is not in the Compact state') { return $false }
  if ($queryText -match 'is in the Compact state') { return $true }
  try {
    if (-not ('Purge.Disk' -as [type])) { Add-Type -Namespace Purge -Name Disk -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern uint GetCompressedFileSizeW(string lpFileName, out uint lpFileSizeHigh);' }
    $checked = 0; $packed = 0
    foreach ($f in @("$env:WINDIR\System32\imageres.dll", "$env:WINDIR\System32\shell32.dll", "$env:WINDIR\explorer.exe")) {
      $fi = New-Object IO.FileInfo $f
      if (-not $fi.Exists -or $fi.Length -le 0 -or ($fi.Attributes -band [IO.FileAttributes]::Compressed)) { continue }
      $hi = [uint32]0; $lo = [Purge.Disk]::GetCompressedFileSizeW($f, [ref]$hi)
      if ($lo -eq [uint32]::MaxValue -and [Runtime.InteropServices.Marshal]::GetLastWin32Error() -ne 0) { continue }
      $checked++; if ((([double]$hi * 4GB) + $lo) -lt ($fi.Length * 0.9)) { $packed++ }
    }
    if ($checked) { return ($packed -gt 0) }
  } catch { }
  return $null
}
function Test-Usb($drive) {
  # True for drives on a USB bus (external disks that Windows still calls "fixed").
  try { [bool]@(Get-Partition -DriveLetter $drive.Substring(0, 1) -ErrorAction Stop | Get-Disk -ErrorAction Stop | Where-Object { "$($_.BusType)" -eq 'USB' -or "$($_.BusType)" -eq '7' }).Count } catch { $false }
}
function Get-BinLimitMB($drive) {
  # The Recycle Bin size limit on a drive in MB, for the account running Purge. 0 means the bin is turned off; $null means unknown.
  try {
    $id = (Get-CimInstance Win32_Volume -Filter "DriveLetter='$drive'" -ErrorAction Stop).DeviceID
    if ("$id" -match '(\{[0-9A-Fa-f-]+\})') {
      $k = Get-ItemProperty -LiteralPath "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\BitBucket\Volume\$($Matches[1])" -ErrorAction Stop
      if ($k.NukeOnDelete -eq 1) { return 0 }
      if ($k.MaxCapacity -gt 0) { return [double]$k.MaxCapacity }
    }
  } catch { }
  return $null
}
function Get-UsedApps {
  # Programs that are clearly still on this PC even if Windows doesn't list them as installed:
  # running ones, ones with a service, and ones with a shortcut that still works. Returns their paths, without Windows' own.
  $exes = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Path } catch { } })
  $exes += @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | ForEach-Object { if ("$($_.PathName)" -match '^\s*"?(.+?\.exe)') { $Matches[1] } })
  try {
    $shell = New-Object -ComObject WScript.Shell
    $links = @(foreach ($d in @("$env:APPDATA\Microsoft\Windows\Start Menu", "$env:ProgramData\Microsoft\Windows\Start Menu")) { Get-ChildItem -LiteralPath $d -Recurse -Force -File -Filter '*.lnk' -ErrorAction SilentlyContinue })
    # Only the desktop itself, not the folders on it: those can be huge.
    $links += @(foreach ($d in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'))) { if ($d) { Get-ChildItem -LiteralPath $d -Force -File -Filter '*.lnk' -ErrorAction SilentlyContinue } })
    $exes += @($links | ForEach-Object { try { $shell.CreateShortcut($_.FullName).TargetPath } catch { } })
  } catch { }
  $skip = @("$env:WINDIR\", "$($env:TEMP.TrimEnd('\'))\")
  $exes | Where-Object { $_ } | Sort-Object -Unique | ForEach-Object {
    $exe = $_
    foreach ($s in $skip) { if ($exe.StartsWith($s, [StringComparison]::OrdinalIgnoreCase)) { return } }
    # A shortcut or service whose program is gone says nothing: that app may well be uninstalled.
    if (-not [IO.File]::Exists($exe)) { return }
    # Leave out the user folder, so the user's own name doesn't count as an app.
    if ($exe.StartsWith("$env:USERPROFILE\", [StringComparison]::OrdinalIgnoreCase)) { $exe = $exe.Substring($env:USERPROFILE.Length) }
    $exe
  }
}
function Test-Installed($folder, $installedText) {
  # True when a folder name matches something installed or in use.
  $name = Get-Norm $folder
  if ($name.Length -ge 3 -and $installedText.Contains($name)) { return $true }
  # Names like com.vendor.app: match on the vendor or app part.
  if ($folder -match '^(com|org|net|io|dev|app|co|me)\..+') {
    foreach ($part in ($folder -split '\.' | Select-Object -Skip 1)) {
      $part = Get-Norm $part
      if ($part.Length -ge 4 -and @('windows', 'desktop', 'electron', 'client') -notcontains $part -and $installedText.Contains($part)) { return $true }
    }
  }
  $false
}
function Get-BinMB($drive) {
  # Size of your Recycle Bin on a drive, asked from Windows. Much faster than adding up every deleted file, and it's exactly what emptying the bin removes.
  try {
    if (-not ('Purge.Bin' -as [type])) { Add-Type -Namespace Purge -Name Bin -ErrorAction Stop -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct Info { public int cbSize; public long Size; public long Items; } [DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SHQueryRecycleBinW(string root, ref Info info);' }
    $i = New-Object 'Purge.Bin+Info'
    $i.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($i)
    if ([Purge.Bin]::SHQueryRecycleBinW("$drive\", [ref]$i) -eq 0) { return [math]::Round($i.Size / 1MB, 1) }
  } catch { }
  Get-SizeMB "$drive\`$Recycle.Bin"
}
function Get-FreeMB($drive) { try { (New-Object System.IO.DriveInfo $drive).AvailableFreeSpace / 1MB } catch { 0 } }
function Format-MB($mb) { if ($mb -ge 1024) { "$([math]::Round($mb / 1024, 2)) GB" } else { "$([math]::Round($mb, 1)) MB" } }
function Read-Yes($question) { Test-Yes (Read-Host "$question Type Y for yes, or just press Enter to skip") }
function Get-PathMB($path) {
  # Size of a file or folder in MB. Folders are measured without following links; a link counts as 0.
  if (-not $path) { return 0 }
  if ([IO.File]::Exists($path)) { try { return [math]::Round((New-Object IO.FileInfo $path).Length / 1MB, 1) } catch { return 0 } }
  if (-not [IO.Directory]::Exists($path) -or (Test-Link $path)) { return 0 }
  Get-SizeMB $path
}
function Clear-Path($path) {
  # Deletes a file, or empties a folder with Clear-Folder (the folder itself stays). Links are left alone.
  if (-not $path) { return }
  if ([IO.File]::Exists($path)) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue }
  elseif (-not (Test-Link $path)) { Clear-Folder $path }
}
$extraDone = New-Object System.Collections.ArrayList
function Add-Freed($name, $mb) { [void]$extraDone.Add([pscustomobject]@{ Name = $name; MB = [math]::Max(0, [math]::Round($mb, 1)) }) }
function Measure-Freed($name, [scriptblock]$work) {
  # For things that can't be measured as a folder: freed = change in free space on the system drive.
  $f0 = Get-FreeMB $sys; & $work; Add-Freed $name ((Get-FreeMB $sys) - $f0)
}
function Clear-Group($title, $paths, $question, [switch]$Quiet) {
  # Shows the size of each path that exists, asks once, then clears them all. Freed = size before minus size after.
  # Returns $true if there was anything to clear. With -Quiet, says nothing when there isn't.
  $found = @(foreach ($p in $paths) { $mb = Get-PathMB $p; if ($mb -gt 0) { [pscustomobject]@{ Path = $p; MB = $mb } } })
  if (-not $found) { if (-not $Quiet) { Write-Host "  ${title}: nothing to clear." -ForegroundColor Green }; return $false }
  $sum = 0; foreach ($f in $found) { $sum += $f.MB }
  Write-Host "  ${title}: $(Format-MB $sum)"
  if ($found.Count -gt 1) { foreach ($f in $found) { Write-Host "    $($f.Path): $(Format-MB $f.MB)" } } else { Write-Host "    $($found[0].Path)" }
  if (Read-Yes "  $question") {
    Write-Host "  Clearing. This can take a few minutes; leave the window open..."
    Start-Clearing $title $sum
    foreach ($f in $found) { Clear-Path $f.Path }
    Stop-Clearing
    $left = 0; foreach ($f in $found) { $left += Get-PathMB $f.Path }
    if ($left -gt 0) { Write-Host "  $(Format-MB $left) was in use and stayed." -ForegroundColor Yellow }
    Add-Freed $title ($sum - $left)
  } else { Write-Host "  Kept." -ForegroundColor Green }
  return $true
}
function Test-RebootPending {
  # True when Windows is waiting for a restart to finish installing updates.
  (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
}
# Every fixed local drive that is ready. CD/DVD, card readers, network, SUBST and USB drives are skipped.
$sys = $env:SystemDrive.ToUpper()
$substed = @(subst 2>$null | ForEach-Object { "$_".Substring(0, 2).ToUpper() })
$fixed = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.Name.Substring(0, 2).ToUpper() } | Where-Object { $_ -ne $sys -and $substed -notcontains $_ } | Sort-Object -Unique)
$extra = @(); $usb = @()
foreach ($d in $fixed) { if (Test-Usb $d) { $usb += $d } else { $extra += $d } }
$drives = @($sys) + $extra
$before = @{}
foreach ($d in $drives) { $before[$d] = Get-FreeGB $d; Write-Host "Free space on $d right now: $($before[$d]) GB" -ForegroundColor Cyan }
if ($usb) { Write-Host "Leaving USB drive(s) $($usb -join ', ') alone." -ForegroundColor Cyan }
Write-Host "Step 1 of 4: deleting temporary files on $sys (files from the last 24 hours stay, a program may still need them)..." -ForegroundColor Cyan
$dayAgo = (Get-Date).AddDays(-1)
foreach ($t in @($env:TEMP, "$env:WINDIR\Temp")) {
  if ($t -and (Test-Path -LiteralPath $t -PathType Container) -and -not (Test-Link $t)) { Start-Clearing $t; Clear-Folder $t $dayAgo; Stop-Clearing }
}
foreach ($t in @("$env:LOCALAPPDATA\CrashDumps", "$env:LOCALAPPDATA\D3DSCache")) {
  if ((Test-Path -LiteralPath $t -PathType Container) -and -not (Test-Link $t)) { Start-Clearing $t; Clear-Folder $t; Stop-Clearing }
}
Write-Host "Step 2 of 4: checking the Recycle Bin and your other drives..." -ForegroundColor Cyan
$cutoff = (Get-Date).AddDays(-7)
$temps = @(); $tempMB = 0; $bins = @()
$binMB = Get-BinMB $sys
if ($binMB -gt 0) { Write-Host "  Recycle Bin on $sys holds $(Format-MB $binMB)"; $bins += $sys }
if (-not $extra) { Write-Host "No other drives found." -ForegroundColor Green }
$n = 0
foreach ($d in $extra) {
  $n++
  Write-Host "  Drive $d ($n of $($extra.Count))"
  foreach ($t in @("$d\Temp", "$d\tmp")) {
    if ((Test-Path -LiteralPath $t -PathType Container) -and -not (Test-Link $t)) {
      $mb = Get-SizeMB $t $cutoff
      if ($mb -gt 0) { Write-Host "    $t has $mb MB of files older than 7 days"; $temps += $t; $tempMB += $mb }
    }
  }
  $binMB = Get-BinMB $d
  if ($binMB -gt 0) { Write-Host "    Recycle Bin on $d holds $(Format-MB $binMB)"; $bins += $d }
}
if ($temps) {
  $answer = Read-Host "Delete files older than 7 days in $($temps -join ', ') ($([math]::Round($tempMB, 1)) MB)? This can't be undone. Type Y for yes, or just press Enter to keep them"
  if (Test-Yes $answer) {
    foreach ($t in $temps) { Write-Host "  Clearing old files in $t"; Start-Clearing $t; Clear-Folder $t $cutoff; Stop-Clearing }
  } else { Write-Host "  Kept the temp files." -ForegroundColor Green }
}
if ($bins) {
  $answer = Read-Host "Empty the Recycle Bin on $($bins -join ', ')? This can't be undone, and it may still hold folders you picked in an earlier run. Type Y for yes, or just press Enter to keep it"
  if (Test-Yes $answer) {
    foreach ($d in $bins) {
      Write-Host "  Emptying Recycle Bin on $d. This can take a few minutes; leave the window open..."
      $had = Get-BinMB $d
      # Clear-RecycleBin can report an error even when it emptied the bin, so look at the bin itself afterwards.
      try { Clear-RecycleBin -DriveLetter $d.Substring(0, 1) -Force -ErrorAction Stop } catch { }
      $left = Get-BinMB $d
      if ($left -le 0) { Write-Host "  Emptied: $(Format-MB $had)." -ForegroundColor Green }
      elseif ($left -lt $had) { Write-Host "  Emptied $(Format-MB ($had - $left)). $(Format-MB $left) couldn't be deleted and stayed." -ForegroundColor Yellow }
      else { Write-Host "  Skipped (could not empty)" -ForegroundColor Yellow }
    }
  } else { Write-Host "  Kept the Recycle Bin." -ForegroundColor Green }
}
Write-Host "Step 3 of 4: looking for leftovers of uninstalled apps (can take a few minutes on a slow disk)..." -ForegroundColor Cyan
$keys = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
$installed = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | ForEach-Object { $_.DisplayName; $_.Publisher; $_.InstallLocation })
# Microsoft Store apps are not in the Uninstall keys, so add their names too.
try { $installed += @(Get-AppxPackage -AllUsers -ErrorAction Stop | ForEach-Object { $_.Name; $_.PackageFamilyName; $_.InstallLocation }) }
catch { try { $installed += @(Get-AppxPackage -ErrorAction Stop | ForEach-Object { $_.Name; $_.PackageFamilyName; $_.InstallLocation }) } catch { } }
# Not every app is on those lists, so add the ones that are clearly still in use.
$installed += @(Get-UsedApps)
# Names are compared without spaces, hyphens, underscores or case, so "Some-App" matches "Some App".
$installedText = Get-Norm (($installed | Where-Object { $_ }) -join '|')
$keep = @('microsoft','windows','packages','temp','programs','common files','windowsapps','package cache','nvidia','nvidia corporation','intel','amd','realtek','google','mozilla','python','pip','npm','npm-cache','node','git','jetbrains','godot','connecteddevicesplatform','comms','publishers','virtualstore','d3dscache','crashdumps','history','placeholdertilelogofolder','squirreltemp','gtk-3.0','microsoft help','dotnet','reference assemblies','windows defender','windows nt','windowspowershell','internet explorer','msbuild','uninstall information',
  # Folders that are part of Windows itself.
  'windows defender advanced threat protection','windows security','windows mail','windows media player','windows multimedia platform','windows photo viewer','windows portable devices','windows sidebar','windows kits','modifiablewindowsapps','ruxim','hyper-v','usoprivate','usoshared','softwaredistribution','windowsholographicdevices','ssh','regid.1991-06.com.microsoft','microsoft onedrive','microsoft devdiv','peerdistrepub','peerdistpub','elevateddiagnostics','tiledatalayer') | ForEach-Object { Get-Norm $_ }
$roots = @("$env:LOCALAPPDATA","$env:APPDATA","$env:ProgramData","$env:ProgramFiles","${env:ProgramFiles(x86)}")
$otherRoots = @(foreach ($d in $extra) { foreach ($r in @("$d\Program Files", "$d\Program Files (x86)", "$d\ProgramData")) { if (Test-Path -LiteralPath $r -PathType Container) { $r } } })
if ($otherRoots) {
  $answer = Read-Host "Also check $($otherRoots -join ', ')? Games and portable apps there often aren't on Windows' list of installed apps, so they can look uninstalled. Type Y for yes, or just press Enter to skip"
  if (Test-Yes $answer) { $roots += $otherRoots } else { Write-Host "  Skipped other drives." -ForegroundColor Green }
}
$leftovers = foreach ($r in $roots) {
  if (-not $r -or -not (Test-Path -LiteralPath $r -PathType Container)) { continue }
  Write-Host "  Checking $r"
  Get-ChildItem -LiteralPath $r -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
    if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
    $name = Get-Norm $_.Name
    if ($keep -contains $name -or $_.Name.StartsWith('.')) { return }
    if (Test-Installed $_.Name $installedText) { return }
    Write-Progress -Activity 'Looking for leftovers' -Status $_.FullName
    # No size minimum: every folder that doesn't match an installed app is listed, empty ones included.
    $m = Measure-Dir $_.FullName
    if ($m.Files -or $m.Skipped) { $empty = 'No' } else { $empty = 'Yes' }
    # The newest file inside says more than the folder's own date, which doesn't move when files deeper down change.
    if ($m.Newest) { $last = (New-Object DateTime $m.Newest, 'Utc').ToLocalTime() } else { $last = $_.LastWriteTime }
    [pscustomobject]@{ 'Size (MB)' = [math]::Round($m.Bytes / 1MB, 1); Empty = $empty; Name = $_.Name; 'Last changed' = $last.ToString('yyyy-MM-dd'); Path = $_.FullName }
  }
}
Write-Progress -Activity 'Looking for leftovers' -Completed
$binned = @{}
if (-not $leftovers) { Write-Host "No leftovers found." -ForegroundColor Green }
else {
  Write-Host "A window will open. Hold Ctrl and click the apps you KNOW you uninstalled, then press OK. Empty folders show Empty = Yes." -ForegroundColor Yellow
  $pick = $leftovers | Sort-Object 'Size (MB)' -Descending | Out-GridView -Title "Pick leftovers of apps you uninstalled (Ctrl+click), then OK. Unsure? Leave it." -PassThru
  foreach ($p in $pick) {
    if ($p.Empty -eq 'Yes') {
      # Empty folders hold nothing, so they always fit in the Recycle Bin.
      if (-not (Test-Empty $p.Path)) { Write-Host "  Kept $($p.Name): something was added to it." -ForegroundColor Yellow; continue }
      Write-Host "Moving to Recycle Bin (empty): $($p.Name)"
      try { Send-ToBin $p.Path } catch { Write-Host "  Skipped (in use)" -ForegroundColor Yellow }
      continue
    }
    $drv = $p.Path.Substring(0, 2).ToUpper()
    $limit = Get-BinLimitMB $drv
    if ($limit -eq 0 -or ($limit -and $p.'Size (MB)' -ge $limit)) {
      # Windows would delete this one for good instead of recycling it, so ask first.
      if ($limit -eq 0) { $why = "the Recycle Bin is turned off on $drv" } else { $why = "it's bigger than the Recycle Bin on $drv can hold ($limit MB)" }
      $answer = Read-Host "$($p.Name) ($($p.'Size (MB)') MB) can't go to the Recycle Bin because $why. Type Y to delete it for good, or just press Enter to keep it"
      if (-not (Test-Yes $answer)) { Write-Host "  Kept $($p.Name)." -ForegroundColor Green; continue }
      Write-Host "Deleting for good: $($p.Name)"
      try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($p.Path, 'OnlyErrorDialogs', 'DeletePermanently') } catch { Write-Host "  Skipped (in use)" -ForegroundColor Yellow }
      continue
    }
    # If the limit is unknown, let Windows show its own dialogs, including "too big for the Recycle Bin".
    if ($null -eq $limit) { $ui = 'AllDialogs' } else { $ui = 'OnlyErrorDialogs' }
    Write-Host "Moving to Recycle Bin: $($p.Name)"
    try { Send-ToBin $p.Path $ui; $binned[$drv] += $p.'Size (MB)' }
    catch {
      $e = $_.Exception; if ($e.InnerException) { $e = $e.InnerException }
      if ($e -is [OperationCanceledException]) { Write-Host "  Kept (cancelled)" -ForegroundColor Green } else { Write-Host "  Skipped (in use)" -ForegroundColor Yellow }
    }
  }
}
Write-Host "Step 4 of 4: extra space. Each item asks first; just press Enter to skip it." -ForegroundColor Cyan

# 1. Windows Update leftovers
Write-Host "[1/11] Windows Update leftovers" -ForegroundColor Cyan
Write-Host "  Old versions of Windows components kept after updates. Windows works out their size while cleaning, so it isn't shown here."
if (Read-Yes "  Clean them up with DISM (/StartComponentCleanup)? Windows does this on its own from time to time; this runs it now. It can take a while, so leave the window open. Purge doesn't use /ResetBase.") {
  if (Test-RebootPending) { Write-Host "  Skipped: Windows is waiting to restart to finish an update. Restart, then run Purge again." -ForegroundColor Yellow }
  else {
    Measure-Freed 'Windows Update cleanup (DISM)' {
      Write-Host "  Running DISM. This can take a while..."
      $p = Start-Process -FilePath "$env:WINDIR\System32\dism.exe" -ArgumentList '/Online /Cleanup-Image /StartComponentCleanup' -NoNewWindow -Wait -PassThru
      # 3010 means DISM finished and Windows wants a restart to complete it.
      if ($p.ExitCode -eq 3010) { Write-Host "  Done. Restart Windows to finish the cleanup." -ForegroundColor Yellow }
      elseif ($null -ne $p.ExitCode -and $p.ExitCode -ne 0) { Write-Host "  DISM stopped with code $($p.ExitCode). Restarting Windows and running Purge again usually fixes this." -ForegroundColor Yellow }
    }
  }
} else { Write-Host "  Skipped." -ForegroundColor Green }
$wuDl = "$env:WINDIR\SoftwareDistribution\Download"
$mb = Get-PathMB $wuDl
if ($mb -gt 0) {
  Write-Host "  Windows Update download folder: $(Format-MB $mb)"
  Write-Host "    $wuDl"
  if (Read-Yes "  Clear it? Windows downloads again anything it still needs.") {
    if (Test-RebootPending) { Write-Host "  Skipped: Windows is waiting to restart to finish an update. Restart, then run Purge again." -ForegroundColor Yellow }
    else {
      $svcs = @(Get-Service -Name wuauserv, bits -ErrorAction SilentlyContinue)
      $wasRunning = @($svcs | Where-Object { $_.Status -eq 'Running' })
      try {
        # No -Force, so services that depend on these are never stopped along with them.
        foreach ($s in $wasRunning) { Stop-Service -InputObject $s -ErrorAction Stop }
        foreach ($s in $svcs) { $s.Refresh(); if ($s.Status -ne 'Stopped') { throw 'busy' } }
        Write-Host "  Clearing. This can take a few minutes; leave the window open..."
        Start-Clearing 'the Windows Update download folder' $mb; Clear-Folder $wuDl; Stop-Clearing
        $left = Get-PathMB $wuDl
        Add-Freed 'Windows Update download folder' ($mb - $left)
      } catch { Write-Host "  Skipped: Windows Update is busy right now. Try again later." -ForegroundColor Yellow }
      finally { foreach ($s in $wasRunning) { Start-Service -InputObject $s -ErrorAction SilentlyContinue } }
    }
  } else { Write-Host "  Kept." -ForegroundColor Green }
} else { Write-Host "  Windows Update download folder: nothing to clear." -ForegroundColor Green }

# 2. Windows.old
Write-Host "[2/11] Windows.old" -ForegroundColor Cyan
$winOld = "$sys\Windows.old"
if (Test-Path -LiteralPath $winOld -PathType Container) {
  Write-Host "  Your previous version of Windows is in $winOld, about $(Format-MB (Get-PathMB $winOld))."
  if (Read-Yes "  Remove it? After this you can't go back to your previous version of Windows, and any files still inside it are gone for good. Copy out anything you need first.") {
    $vc = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    $cm = "$env:WINDIR\System32\cleanmgr.exe"
    $flag = $null
    if ((Test-Path -LiteralPath $cm) -and (Test-Path -LiteralPath "$vc\Previous Installations")) {
      # Pick a Disk Cleanup preset number nothing else uses, so only "Previous Windows installation(s)" runs.
      foreach ($i in 4729..4739) {
        $name = 'StateFlags{0:D4}' -f $i
        $used = @(Get-ChildItem -LiteralPath $vc -ErrorAction SilentlyContinue | Where-Object { $null -ne (Get-ItemProperty -LiteralPath $_.PSPath -Name $name -ErrorAction SilentlyContinue) })
        if (-not $used) { $flag = $i; break }
      }
    }
    if ($null -eq $flag) { Write-Host "  Purge can't remove it safely on this PC. Use Settings > System > Storage > Temporary files > Previous Windows installation(s) instead." -ForegroundColor Yellow }
    else {
      Measure-Freed 'Windows.old' {
        Write-Host "  Removing it with Windows' own Disk Cleanup. A small window may open; this can take a few minutes..."
        $name = 'StateFlags{0:D4}' -f $flag
        try {
          New-ItemProperty -LiteralPath "$vc\Previous Installations" -Name $name -Value 2 -PropertyType DWord -Force | Out-Null
          Start-Process -FilePath $cm -ArgumentList "/sagerun:$flag" -Wait
        } catch { Write-Host "  Disk Cleanup didn't run." -ForegroundColor Yellow }
        finally { Remove-ItemProperty -LiteralPath "$vc\Previous Installations" -Name $name -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $winOld) { Write-Host "  Some of Windows.old is still there. Settings > System > Storage > Temporary files can remove the rest." -ForegroundColor Yellow }
      }
    }
  } else { Write-Host "  Kept." -ForegroundColor Green }
} else { Write-Host "  No Windows.old folder." -ForegroundColor Green }

# 3. Hibernation file
Write-Host "[3/11] Hibernation file" -ForegroundColor Cyan
$mb = Get-PathMB "$sys\hiberfil.sys"
if ($mb -gt 0) {
  Write-Host "  $sys\hiberfil.sys: $(Format-MB $mb)"
  Write-Host "  O = turn hibernation off and delete the file. This also turns off Fast Startup (starting up from a full shutdown can be a bit slower), and a laptop can no longer hibernate itself when the battery runs very low."
  Write-Host "  S = shrink the file to about half. Fast Startup keeps working, but Hibernate (and hibernating on very low battery) goes away."
  Write-Host "  To undo either one later, run 'powercfg /h on' and then 'powercfg /h /type full' as admin."
  $ans = "$(Read-Host '  Type O to turn it off, S to shrink it, or just press Enter to skip')".Trim().ToUpper()
  if ($ans -eq 'O') {
    Measure-Freed 'Hibernation file' {
      & powercfg.exe /h off | Out-Host
      if ($LASTEXITCODE -ne 0) { Write-Host "  Windows didn't turn hibernation off." -ForegroundColor Yellow } else { Write-Host "  Hibernation is off." }
    }
  } elseif ($ans -eq 'S') {
    Measure-Freed 'Hibernation file (shrunk)' {
      & powercfg.exe /h /type reduced | Out-Host
      if ($LASTEXITCODE -ne 0) { Write-Host "  Windows didn't shrink the hibernation file." -ForegroundColor Yellow } else { Write-Host "  Hibernation file shrunk. Fast Startup still works." }
    }
  } else { Write-Host "  Kept." -ForegroundColor Green }
} else { Write-Host "  No hibernation file (hibernation is already off)." -ForegroundColor Green }

# 4. Developer caches (only the ones on this PC). Each one fills up again as your tools need it.
Write-Host "[4/11] Developer caches" -ForegroundColor Cyan
$devCaches = @(
  @{ Name = 'npm cache'; Path = "$env:LOCALAPPDATA\npm-cache" },
  @{ Name = 'pip cache'; Path = "$env:LOCALAPPDATA\pip\Cache" },
  @{ Name = 'Gradle caches'; Path = "$env:USERPROFILE\.gradle\caches" },
  @{ Name = 'Yarn cache'; Path = "$env:LOCALAPPDATA\Yarn\Cache" },
  @{ Name = 'Yarn Berry cache'; Path = "$env:LOCALAPPDATA\Yarn\Berry\cache" },
  @{ Name = 'pnpm cache'; Path = "$env:LOCALAPPDATA\pnpm-cache" },
  @{ Name = 'Godot shader cache'; Path = "$env:APPDATA\Godot\shader_cache" }
)
$anyDev = $false
foreach ($c in $devCaches) {
  if (Clear-Group $c.Name @($c.Path) "Clear the $($c.Name)? It's downloaded or rebuilt again when needed. Close your editor or build tools first." -Quiet) { $anyDev = $true }
}
# The pnpm store is shared with your projects, so it's only pruned with pnpm's own command.
$pnStore = "$env:LOCALAPPDATA\pnpm\store"
$mb = Get-PathMB $pnStore
if ($mb -gt 0) {
  $anyDev = $true
  Write-Host "  pnpm store: $(Format-MB $mb)"
  Write-Host "    $pnStore"
  if (Get-Command pnpm -ErrorAction SilentlyContinue) {
    if (Read-Yes "  Remove packages no project uses with 'pnpm store prune'? Packages your projects use stay.") {
      Measure-Freed 'pnpm store (prune)' { & pnpm store prune | Out-Host }
    } else { Write-Host "  Kept." -ForegroundColor Green }
  } else { Write-Host "  pnpm isn't on PATH here, so Purge leaves the store alone." -ForegroundColor Green }
}
# Android emulators are only measured, never deleted.
if ($env:ANDROID_AVD_HOME) { $avd = $env:ANDROID_AVD_HOME } elseif ($env:ANDROID_USER_HOME) { $avd = "$env:ANDROID_USER_HOME\avd" } else { $avd = "$env:USERPROFILE\.android\avd" }
$mb = Get-PathMB $avd
if ($mb -gt 0) {
  $anyDev = $true
  Write-Host "  Android emulators (AVDs) use $(Format-MB $mb) in $avd. Purge doesn't delete these; remove ones you don't need in Android Studio's Device Manager." -ForegroundColor Cyan
}
if (-not $anyDev) { Write-Host "  No developer caches found." -ForegroundColor Green }

# 5. Installer and updater leftovers. These are downloads and unpacked installers that apps keep after they install or update.
Write-Host "[5/11] Installer and updater leftovers" -ForegroundColor Cyan
$inst = New-Object System.Collections.ArrayList
foreach ($p in @("$env:LOCALAPPDATA\SquirrelTemp", "$env:LOCALAPPDATA\Downloaded Installations", "$env:ProgramData\NVIDIA Corporation\Downloader", "$sys\NVIDIA", "$sys\AMD")) { [void]$inst.Add($p) }
# Apps that update with Squirrel (Discord, Slack, GitHub Desktop, Teams classic...) have Update.exe and a packages folder.
# Their old update packages go; the newest full package stays, so the next update still works.
Get-ChildItem -LiteralPath $env:LOCALAPPDATA -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
  if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
  $pk = Join-Path $_.FullName 'packages'
  if (-not ([IO.File]::Exists((Join-Path $_.FullName 'Update.exe')) -and [IO.Directory]::Exists($pk)) -or (Test-Link $pk)) { return }
  [void]$inst.Add((Join-Path $pk 'SquirrelTemp'))
  $nupkg = @(Get-ChildItem -LiteralPath $pk -Filter '*.nupkg' -File -Force -ErrorAction SilentlyContinue)
  $newestFull = $nupkg | Where-Object { $_.Name -notmatch '-delta\.nupkg$' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  foreach ($f in $nupkg) { if (-not $newestFull -or $f.FullName -ne $newestFull.FullName) { [void]$inst.Add($f.FullName) } }
}
# Apps that update with electron-updater keep downloaded updates in a "pending" folder.
Get-ChildItem -LiteralPath $env:LOCALAPPDATA -Directory -Force -Filter '*-updater' -ErrorAction SilentlyContinue | ForEach-Object { [void]$inst.Add((Join-Path $_.FullName 'pending')) }
[void](Clear-Group 'Installer and updater leftovers' @($inst) "Delete them? Apps download again anything they need for their next update. Close Discord, Slack and similar apps first.")

# 6. Delivery Optimization cache
Write-Host "[6/11] Delivery Optimization cache" -ForegroundColor Cyan
if ((Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) -and (Get-Command Get-DeliveryOptimizationPerfSnap -ErrorAction SilentlyContinue)) {
  $doMB = $null
  try { $doMB = [math]::Round((Get-DeliveryOptimizationPerfSnap -ErrorAction Stop).CacheSizeBytes / 1MB, 1) } catch { }
  if ($null -ne $doMB -and $doMB -le 0) { Write-Host "  Nothing to clear." -ForegroundColor Green }
  else {
    if ($null -eq $doMB) { Write-Host "  Windows Update and Store downloads kept to share with other PCs (size unknown)." }
    else { Write-Host "  Windows Update and Store downloads kept to share with other PCs: $(Format-MB $doMB)" }
    if (Read-Yes "  Clear it? Windows downloads again anything it still needs.") {
      try {
        Delete-DeliveryOptimizationCache -Force -ErrorAction Stop
        if ($null -ne $doMB) {
          $left = 0; try { $left = (Get-DeliveryOptimizationPerfSnap -ErrorAction Stop).CacheSizeBytes / 1MB } catch { }
          Add-Freed 'Delivery Optimization cache' ($doMB - $left)
        } else { Add-Freed 'Delivery Optimization cache' 0 }
      } catch { Write-Host "  Skipped (Windows couldn't clear it)." -ForegroundColor Yellow }
    } else { Write-Host "  Kept." -ForegroundColor Green }
  }
} else { Write-Host "  Not available on this version of Windows." -ForegroundColor Green }

# 7. Crash dumps and error reports
Write-Host "[7/11] Crash dumps and error reports" -ForegroundColor Cyan
Write-Host "  Your app crash dumps were already cleared in step 1."
[void](Clear-Group 'Crash dumps and error reports' @("$env:WINDIR\MEMORY.DMP", "$env:WINDIR\Minidump", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") "Delete them? You only need these if you're looking into why something crashed.")

# 8. GPU shader caches
Write-Host "[8/11] GPU shader caches" -ForegroundColor Cyan
Write-Host "  The DirectX shader cache was already cleared in step 1."
[void](Clear-Group 'GPU shader caches' @("$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache") "Clear them? Games rebuild them, so the first launch after can load slower or stutter a little.")

# 9. Thumbnail and icon cache (files Explorer has open are skipped; Explorer is never closed)
Write-Host "[9/11] Thumbnail and icon cache" -ForegroundColor Cyan
$exDir = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
$thumbs = @()
if ((Test-Path -LiteralPath $exDir -PathType Container) -and -not (Test-Link $exDir)) { $thumbs += @(Get-ChildItem -LiteralPath $exDir -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'thumbcache_*.db' -or $_.Name -like 'iconcache_*.db' }) }
$legacyIcons = Get-Item -LiteralPath "$env:LOCALAPPDATA\IconCache.db" -Force -ErrorAction SilentlyContinue
if ($legacyIcons) { $thumbs += $legacyIcons }
$mb = [math]::Round((($thumbs | Measure-Object Length -Sum).Sum) / 1MB, 1)
if ($mb -gt 0) {
  Write-Host "  Thumbnail and icon cache: $(Format-MB $mb)"
  if (Read-Yes "  Clear it? Explorer rebuilds it as you browse folders. Files Explorer is using right now stay.") {
    $left = 0
    foreach ($t in $thumbs) { try { Remove-Item -LiteralPath $t.FullName -Force -ErrorAction Stop } catch { $left += $t.Length / 1MB } }
    if ($left -gt 0) { Write-Host "  $(Format-MB $left) was in use by Explorer and stayed." -ForegroundColor Yellow }
    Add-Freed 'Thumbnail and icon cache' ($mb - $left)
  } else { Write-Host "  Kept." -ForegroundColor Green }
} else { Write-Host "  Thumbnail and icon cache: nothing to clear." -ForegroundColor Green }

# 10. Browser caches. Only cached copies of web pages: history, passwords, cookies and sign-ins are in other files and stay.
Write-Host "[10/11] Browser caches" -ForegroundColor Cyan
$browsers = @(
  @{ Name = 'Chrome cache'; Process = 'chrome'; Data = "$env:LOCALAPPDATA\Google\Chrome\User Data"; Caches = @('Cache', 'Code Cache', 'GPUCache') },
  @{ Name = 'Edge cache'; Process = 'msedge'; Data = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"; Caches = @('Cache', 'Code Cache', 'GPUCache') },
  @{ Name = 'Brave cache'; Process = 'brave'; Data = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"; Caches = @('Cache', 'Code Cache', 'GPUCache') },
  @{ Name = 'Firefox cache'; Process = 'firefox'; Data = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"; Caches = @('cache2') }
)
$anyBrowser = $false
foreach ($b in $browsers) {
  if (-not (Test-Path -LiteralPath $b.Data -PathType Container)) { continue }
  # Each profile has its own cache folders.
  $paths = @(foreach ($prof in @(Get-ChildItem -LiteralPath $b.Data -Directory -Force -ErrorAction SilentlyContinue)) {
    if ($prof.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
    foreach ($c in $b.Caches) { $cp = Join-Path $prof.FullName $c; if ([IO.Directory]::Exists($cp)) { $cp } }
  })
  if (-not $paths) { continue }
  $anyBrowser = $true
  # Clearing a cache under a running browser can break it until the next restart, so that one is skipped.
  if (Get-Process -Name $b.Process -ErrorAction SilentlyContinue) { Write-Host "  $($b.Name): skipped, the browser is open. Close it and run Purge again to clear this." -ForegroundColor Yellow; continue }
  [void](Clear-Group $b.Name $paths "Clear it? History, passwords and sign-ins stay. Pages load a little slower the first time after.")
}
if (-not $anyBrowser) { Write-Host "  No browser caches found." -ForegroundColor Green }

# 11. CompactOS
Write-Host "[11/11] CompactOS (compress Windows' own files)" -ForegroundColor Cyan
$cq = @(& compact.exe /compactos:query 2>&1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
foreach ($l in $cq) { Write-Host "  $l" }
$isCompact = Test-CompactOS ($cq -join ' ')
if ($isCompact -eq $true) { Write-Host "  Already compact." -ForegroundColor Green }
elseif (Read-Yes "  Turn on CompactOS (compact /compactos:always)? It's a built-in Windows feature and safe, but it can take a long time, and slow PCs can feel a little slower afterwards. How much it saves depends on the PC. To undo it, run 'compact /compactos:never' as admin.") {
  Measure-Freed 'CompactOS' {
    Write-Host "  Compressing Windows files. This can take a long time; leave the window open..."
    $p = Start-Process -FilePath "$env:WINDIR\System32\compact.exe" -ArgumentList '/compactos:always' -NoNewWindow -Wait -PassThru
    if ($null -ne $p.ExitCode -and $p.ExitCode -ne 0) { Write-Host "  compact stopped with code $($p.ExitCode)." -ForegroundColor Yellow }
  }
} else { Write-Host "  Skipped." -ForegroundColor Green }

Write-Host ""
if ($extraDone.Count) {
  Write-Host "Extra space:" -ForegroundColor Cyan
  foreach ($e in $extraDone) {
    if ($e.MB -gt 0) { Write-Host "  $($e.Name): freed about $(Format-MB $e.MB)" -ForegroundColor Green }
    else { Write-Host "  $($e.Name): no change measured" -ForegroundColor Yellow }
  }
}
$total = 0
foreach ($d in $drives) {
  $after = Get-FreeGB $d
  $freed = [math]::Round($after - $before[$d], 2)
  $total += $freed
  if ($freed -ge 0) { Write-Host "Free space on $d now: $after GB (was $($before[$d]) GB), freed $freed GB." -ForegroundColor Green }
  else { Write-Host "Free space on $d now: $after GB (was $($before[$d]) GB), $(-$freed) GB less. Other programs wrote to it while Purge ran." -ForegroundColor Yellow }
  if ($binned[$d]) { Write-Host "  About $([math]::Round($binned[$d] / 1024, 2)) GB more on $d once you empty the Recycle Bin." -ForegroundColor Cyan }
}
$total = [math]::Round($total, 2)
if ($total -ge 0) { Write-Host "Done! Freed $total GB in total across $($drives.Count) drive(s)." -ForegroundColor Green }
else { Write-Host "Done! Free space went down by $(-$total) GB across $($drives.Count) drive(s), because other programs wrote to disk while Purge ran." -ForegroundColor Yellow }
$binnedMB = 0; foreach ($v in $binned.Values) { $binnedMB += $v }
if ($binnedMB -gt 0) { Write-Host "Picked folders are in the Recycle Bin: about $([math]::Round($binnedMB / 1024, 2)) GB more once you empty it. Empty it when you're sure everything still works." -ForegroundColor Cyan }
