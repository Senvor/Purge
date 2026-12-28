<div align="center">

# Purge

**Free up space on Windows in one double-click.**

<img src="docs/img/logo.svg" alt="Purge logo" width="128" />

Most of the Junk on an Old PC isn't your apps, it's the stuff they left behind.

![Hackatime](https://hackatime.hackclub.com/api/v1/badge/U0B4TE3MN1G/Senvor/Purge)

**[Website](https://purge.senvor.dev)**

<a href="https://purge.senvor.dev"><img src="images/terminal.png" alt="Purge running in the terminal" width="800" /></a>

</div>

---

## What is it?

Purge is a single `.bat` file for Windows 10 and 11. No installer, no account, nothing running in the background. You double-click it and it cleans up.

It clears out temp files, then finds the big Leftover Folders that apps leave behind after you uninstall them. It only deletes what you pick, and picked folders go to the Recycle Bin, so you can usually get them back. After that it offers extra cleanups, like Windows Update leftovers and developer caches, and asks about each one.

At the end it tells you how much space each extra item freed, how much you got back on each drive and in total, plus how much more you'll get once you empty the Recycle Bin.

## Why I Built It

My PC is old and kept running out of space. Most of it wasn't the apps I had. It was junk from apps I had uninstalled months ago, plus gigabytes of temp files. The usual cleaner apps are full of ads or want you to pay, so I wrote a small script that does the useful part and nothing else.

## Features

- **Temp files and Recycle Bins**: clears your Temp folder and `C:\Windows\Temp` (files from the last 24 hours stay, since a running program or installer may still need them), crash dumps and the DirectX shader cache. On every other internal drive (`D:`, `E:`...) it asks before deleting files older than 7 days in `\Temp` and `\tmp`. It shows how much your Recycle Bin holds on each drive, `C:` included, and asks before emptying it.
- **Leftover app folders**: scans `AppData`, `ProgramData` and `Program Files` for folders of any size that don't match anything still installed (including Microsoft Store apps) or still in use, empty folders included, and lets **you** pick which ones go. `Program Files` and `ProgramData` on other drives are only checked if you say yes.
- **Extra space** (optional): a last step that shows each item's size (where Windows lets it be measured) and asks **Y** or **Enter** to skip, one item at a time:
  - **Windows Update leftovers**: runs `DISM /Online /Cleanup-Image /StartComponentCleanup` (without `/ResetBase`, and it can take a while), and separately offers to clear `C:\Windows\SoftwareDistribution\Download`. For that folder it stops Windows Update and BITS, then starts them again. If Windows is waiting to restart for an update, it skips both and asks you to restart first. When DISM finishes but needs a restart (code 3010), Purge says so instead of calling it a failure.
  - **Windows.old**: removed with Windows' own Disk Cleanup. Afterwards you can't go back to your previous version of Windows.
  - **Hibernation file**: shows the size of `hiberfil.sys` and lets you pick. **O** runs `powercfg /h off`: the file goes, but so do Fast Startup and a laptop's hibernate on very low battery. **S** runs `powercfg /h /type reduced`: the file shrinks to about half and Fast Startup keeps working, but Hibernate goes away. Undo either with `powercfg /h on` and then `powercfg /h /type full`.
  - **Developer caches**, only the ones on your PC: npm, pip, Gradle, Yarn, pnpm and the Godot shader cache. Each one is asked about on its own. The pnpm store is only pruned with `pnpm store prune`, so packages your projects use stay. Android emulators (AVDs) are only measured, never deleted.
  - **Installer and updater leftovers**: `%LOCALAPPDATA%\SquirrelTemp`, old update packages of apps that update with Squirrel (Discord, Slack, GitHub Desktop and others, and the newest full package stays so updates keep working), downloaded updates waiting in `*-updater\pending` folders, NVIDIA's driver downloads in `ProgramData\NVIDIA Corporation\Downloader`, the unpacked driver installers in `C:\NVIDIA` and `C:\AMD`, and `%LOCALAPPDATA%\Downloaded Installations`. These can add up to tens of GB.
  - **Delivery Optimization cache** (`Delete-DeliveryOptimizationCache -Force`).
  - **Crash dumps and error reports**: `C:\Windows\MEMORY.DMP`, `C:\Windows\Minidump`, and Windows Error Reporting's `ReportArchive` and `ReportQueue`. Your app crash dumps in `%LOCALAPPDATA%\CrashDumps` are already cleared with the temp files.
  - **GPU shader caches**: NVIDIA and AMD shader caches, if you have them. The DirectX shader cache is already cleared with the temp files. Games rebuild them, so the first launch after can be slower.
  - **Thumbnail and icon cache**: only the files Explorer isn't using. Explorer is never closed.
  - **Browser caches**: Chrome, Edge, Brave and Firefox, every profile. Only cached pages go. History, passwords, cookies and sign-ins stay. A browser that's open is skipped.
- **Freed space report**: at the end you see what each item freed, per drive and in total.

## How to Use It

1. Download [`Purge.bat`](https://github.com/Senvor/Purge/releases/latest/download/Purge.bat) from the [latest release](https://github.com/Senvor/Purge/releases/latest).
2. Double-click it and click **Yes** when Windows asks for admin rights. If you see "Windows protected your PC", click **More info**, then **Run anyway**.
3. Temp files on `C:` get cleared on their own. Purge asks first before deleting old temp files on other drives or emptying the Recycle Bin: type **Y** for yes, or just press **Enter** to keep things as they are.
4. A window opens with a list of leftover folders. Hold **Ctrl** and click only the apps you *know* you uninstalled, then press **OK**. Not sure about one? Leave it. Empty folders show **Empty = Yes**, **Inside** shows the first few things a folder holds, and **Last changed** is the date of the newest file inside. On a slow hard disk the scan can take a few minutes.
5. Extra space: for each item Purge shows its size and asks. Type **Y** for yes, or press **Enter** to skip it. DISM can take a long time if you say yes.
6. Check that everything still works, then empty the Recycle Bin.

Purge only deletes what you pick: nothing in the leftover list is moved unless you pick it. It doesn't clean the registry. The only setting it changes is hibernation, if you say yes to it in the extra space step, and to remove Windows.old it sets a Disk Cleanup option for that one run and removes it again afterwards.

## Getting Started

### Dependencies

- Windows 10 or 11
- Admin rights (Purge asks for them when it starts)
- Windows PowerShell, which already comes with Windows, so there's nothing to install

### Installing

Grab [`Purge.bat`](https://github.com/Senvor/Purge/releases/latest/download/Purge.bat) from the [latest release](https://github.com/Senvor/Purge/releases/latest), or clone the repo:

```
git clone https://github.com/Senvor/Purge.git
cd Purge
```

There's no build step and no packages.

### Running it

Double-click `Purge.bat` and click **Yes** on the admin prompt. Then follow the steps in [How to Use It](#how-to-use-it).

## Help

- "Windows protected your PC"? Click **More info**, then **Run anyway**.
- Purge says it needs admin rights? Nothing was changed. Run it again and click **Yes** when Windows asks, or right-click `Purge.bat` and pick **Run as administrator**.
- Scan taking ages? On a slow hard disk it can take a few minutes. Give it time.
- Picked a folder you still needed? Picked folders go to the Recycle Bin, so restore it from there before you empty the bin.
- Turned on CompactOS with an old version? Run `compact /compactos:never` as admin to undo it (see below).

### Good to know

- **How it decides an app is gone.** A folder is only listed if its name doesn't match an installed app, a Store app, a running program, a Windows service, or a Start menu or desktop shortcut that still works. Windows' own folders are left out too. Empty folders are listed even if the name looks like an installed app, since there's nothing in them to lose. It can still be wrong, so pick only what you know.
- **Earlier picks wait in the Recycle Bin.** If you say yes to emptying the bin on `C:`, folders you picked in an earlier run go for good.
- **The Recycle Bin has a size limit.** If a picked folder is bigger than the Recycle Bin on its drive can hold (or the bin is turned off), Windows would delete it for good. Purge checks this first and asks you before deleting it permanently. If it can't read the limit, Windows shows its own "too big for the Recycle Bin" prompt.
- **It cleans the account that clicks Yes.** If you're on a standard account and someone else types an admin password on the Windows prompt, Purge runs as that admin account. Your Temp and `AppData` folders are then *theirs*, not yours. The Recycle Bin it shows and empties is theirs too.
- **USB drives are left alone**, along with CD/DVD drives, card readers, network drives and `SUBST` drives.
- **Folders in `AppData` can hold app data** like settings or game saves. Pick only apps you know you uninstalled.
- **Extra space items can't be undone from the Recycle Bin.** Caches and Windows Update files are deleted for good (your tools and Windows download or rebuild them as needed), and Windows.old can't be brought back. Hibernation can be turned back on with the commands above.
- **CompactOS is gone.** Up to v1.3.0, Purge offered to compress Windows' own files. That saves space but can slow the PC down, so it was removed. If you turned it on, undo it by running `compact /compactos:never` as admin.
- **Freed amounts are measured, not guessed.** For folders Purge compares the size before and after. For DISM, Windows.old, hibernation and pnpm it compares free space on the system drive, so another program writing to disk at the same time can make the number a little off.

## Tech Stack

- **Batch** - asks for admin rights and launches the script
- **Windows PowerShell** - finds and cleans the folders
- **Windows' own tools** - DISM, Disk Cleanup and `powercfg` for the extra space step
- **Microsoft.VisualBasic** - sends picked folders to the Recycle Bin
- **GitHub Actions** - attaches `Purge.bat` to each release
- **GitHub Pages** - hosts the website

## Project Structure

```
Purge/
├── .github/workflows/
│   └── release-asset.yml  # attaches Purge.bat to each release
├── docs/                  # website (purge.senvor.dev)
│   ├── index.html         # the page
│   ├── fonts/             # web fonts
│   ├── img/               # logo, icons, link preview and screenshot
│   └── CNAME              # custom domain for GitHub Pages
├── images/                # README images
├── Purge.bat              # the cleaner (batch launcher + PowerShell)
├── .gitattributes         # keeps Windows line endings in .bat files
└── LICENSE                # MIT License
```

## What I Learned

- Writing a real Windows batch script, and how weird batch syntax can get
- Where Windows and apps actually hide junk: Temp, AppData, ProgramData and update caches
- Matching leftover folders against installed apps (Store apps too) so nothing in use gets deleted
- Using built-in tools like DISM, powercfg and Disk Cleanup safely
- Always asking before deleting anything that can't come back

## AI Usage

I made Purge because my old PC kept running out of space. I used AI coding tools to help write and debug parts of the batch and PowerShell script, and to make the new logo. I also used an AI assistant for this README (it wrote the What I Learned section in my voice from what I told it) and repo chores. I ran it on my own PC to test each cleanup step and decided what it should and shouldn't delete.

## License

This project is licensed under the [MIT License](LICENSE). You're free to use, modify, and share it, as long as the original copyright notice is kept.
