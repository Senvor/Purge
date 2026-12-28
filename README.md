<div align="center">

# Purge

**Free up space on Windows in one double-click.**

<img src="docs/img/logo.svg" alt="Purge logo" width="128" />

Where does all the space on an old PC go? Mostly to junk from apps you already uninstalled, it turns out.

![Hackatime](https://hackatime.hackclub.com/api/v1/badge/U0B4TE3MN1G/Senvor/Purge)

**[Website](https://purge.senvor.dev)**

<a href="https://purge.senvor.dev"><img src="images/terminal.png" alt="Purge running in the terminal" width="800" /></a>

</div>

---

## What is it?

Purge is a single `.bat` file for Windows 10 and 11. No installer, no account, nothing running in the background. You double-click it and it cleans up.

It clears temp files, then finds the Leftover Folders apps leave behind after you uninstall them. You pick which ones go, and they go to the Recycle Bin, so you can usually get them back. After that it offers some extra cleanups and asks about each one. At the end it tells you how much space you got back.

## Why I Built It

My PC is old and kept running out of space. Most of it wasn't the apps I had, it was junk from apps I uninstalled months ago, plus gigabytes of temp files. The usual cleaner apps are full of ads or want you to pay, so I wrote a small script that does the useful part and nothing else.

## Features

- **Temp files**: clears your Temp folders, crash dumps and the DirectX shader cache. Files from the last 24 hours stay.
- **Leftover app folders**: finds folders that don't match anything still installed, and **you** pick which ones go.
- **Recycle Bin**: shows how much each drive's bin holds and asks before emptying it.
- **Extra space** (optional, asked one by one): Windows Update leftovers, Windows.old, the hibernation file, developer caches (npm, pip, Gradle and more), old installers, GPU shader caches and browser caches.
- **Freed space report** for each item, each drive and in total.
- **USB and network drives** are left alone.

## How to Use It

1. Download [`Purge.bat`](https://github.com/Senvor/Purge/releases/latest/download/Purge.bat) from the [latest release](https://github.com/Senvor/Purge/releases/latest).
2. Double-click it and click **Yes** on the admin prompt.
3. Type **Y** for yes, or press **Enter** to skip.
4. In the leftover list, hold **Ctrl** and click only apps you *know* you uninstalled, then press **OK**.
5. Check everything still works, then empty the Recycle Bin.

## Is It Safe?

- **It only deletes what you pick.** Apart from temp files on `C:`, nothing goes without a yes.
- **Picked folders go to the Recycle Bin**, so you can get them back. If a folder is too big for the bin, Purge asks before deleting it for good.
- **It checks before listing a folder.** A folder only shows up if it doesn't match an installed app, a Store app, a running program, a service or a working shortcut.
- **No registry cleaning**, and it doesn't touch your settings (except hibernation, if you say yes).
- **It's one file you can read.** Open `Purge.bat` in Notepad and see exactly what it does.

## Getting Started

### Dependencies

- Windows 10 or 11
- Admin rights (Purge asks when it starts)
- Windows PowerShell, which already comes with Windows

### Installing

Grab [`Purge.bat`](https://github.com/Senvor/Purge/releases/latest/download/Purge.bat), or clone the repo:

```
git clone https://github.com/Senvor/Purge.git
cd Purge
```

There's no build step and no packages.

### Running it

Double-click `Purge.bat` and click **Yes**. Then follow [How to Use It](#how-to-use-it).

## Help

- "Windows protected your PC"? Click **More info**, then **Run anyway**.
- Says it needs admin rights? Nothing was changed. Run it again and click **Yes**.
- Scan taking ages? On a slow hard disk it can take a few minutes.
- Picked a folder you still needed? Restore it from the Recycle Bin before you empty it.
- Extra space items are deleted for good, and Windows.old can't come back after it's gone.
- Turned on CompactOS with an old version? Run `compact /compactos:never` as admin to undo it.

## Tech Stack

- **Batch** - asks for admin rights and starts the script
- **Windows PowerShell** - finds and cleans the folders
- **DISM, Disk Cleanup and powercfg** - the extra space step
- **GitHub Actions** - attaches `Purge.bat` to each release
- **GitHub Pages** - hosts the website

## Project Structure

```
Purge/
├── Purge.bat      # the cleaner (batch + PowerShell)
├── docs/          # website (purge.senvor.dev)
├── images/        # README images
├── .github/       # release workflow
└── LICENSE
```

## What I Learned

- Writing a real Windows batch script, and how weird batch syntax can get
- Where Windows and apps actually hide junk: Temp, AppData, ProgramData and update caches
- Matching leftover folders against installed apps (Store apps too) so nothing in use gets deleted
- Using built-in tools like DISM, powercfg and Disk Cleanup safely
- Always asking before deleting anything that can't come back

## License

This project is licensed under the [MIT License](LICENSE). You're free to use, modify, and share it, as long as the original copyright notice is kept.
