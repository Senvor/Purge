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

It is a small cleaner for Windows that is just one .bat file. There's no installer, no account and nothing running in the background. You double-click it, say yes to the admin box, and it starts cleaning.

First it clears out temp files. Then it looks for the folders apps leave behind after you uninstall them, and shows you a list so you pick which ones go. Those go to the Recycle Bin, so if you pick the wrong one you can still get it back. After that it asks you about some bigger cleanups one by one, and at the end it tells you how much space you got back.

## Why I Built It

My PC is old and the C drive kept filling up. When I looked into it, most of the space wasn't even my apps, it was leftover junk from apps I deleted months ago, plus a lot of temp files. The cleaner apps I tried were full of ads or wanted money, so I wrote my own script that only does the useful part.

## Features

- **Temp files**: clears the Temp folders, crash dumps and shader cache. Anything from the last 24 hours is kept.
- **Leftover app folders**: finds folders that don't belong to any installed app, and you choose which ones to delete.
- **Recycle Bin check**: shows how much each drive's bin is holding and asks before emptying it.
- **Extra space** (optional): Windows Update leftovers, Windows.old, the hibernation file, dev caches like npm and pip, old installers and browser caches. It asks about each one.
- **Space report** at the end, for each item and each drive.
- **USB and network drives** are skipped.

## Controls

- **Y** - yes, clean this
- **Enter** - skip it
- **Ctrl + Click** - pick more than one folder in the leftover list
- **OK** - delete the folders you picked

## Is It Safe?

- It only deletes what you say yes to. The only thing it clears on its own is temp files on C:.
- Picked folders go to the Recycle Bin first. If a folder is too big for the bin, it asks you before deleting it for good.
- Before a folder shows up in the list, it checks it against installed apps, Store apps, running programs, services and shortcuts, so stuff you still use doesn't show up.
- It doesn't touch the registry or your settings (except hibernation, and only if you say yes).
- It's one file, so you can open Purge.bat in Notepad and read every line of it.

## Getting Started

### Dependencies

- Windows 10 or 11
- Admin rights (it asks when it starts)
- Windows PowerShell, which already comes with Windows

### Installing

Download [`Purge.bat`](https://github.com/Senvor/Purge/releases/latest/download/Purge.bat) from the [latest release](https://github.com/Senvor/Purge/releases/latest), or clone it:

```
git clone https://github.com/Senvor/Purge.git
cd Purge
```

There's no build step and no packages.

### Running it

1. Double-click `Purge.bat` and click **Yes** on the admin box
2. Answer the questions with **Y** or **Enter**
3. In the leftover list, only pick apps you know you uninstalled
4. Check everything still works, then empty the Recycle Bin

## Help

- "Windows protected your PC"? Click **More info**, then **Run anyway**.
- It says it needs admin? Nothing changed yet. Run it again and click **Yes**.
- Scan is slow? On an old hard disk it can take a few minutes, just let it run.
- Deleted a folder you needed? Get it back from the Recycle Bin before you empty it.
- The extra space items are gone for good, and Windows.old can't come back after it's deleted.

## Tech Stack

- **Batch** - asks for admin and starts everything
- **Windows PowerShell** - finds and cleans the folders
- **DISM, Disk Cleanup and powercfg** - the extra space step
- **GitHub Actions** - puts `Purge.bat` on each release
- **GitHub Pages** - hosting the website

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

- Writing a proper batch script, and how strange batch syntax gets.
- Where Windows and apps actually hide their junk, like Temp, AppData and ProgramData.
- Checking folders against installed apps so nothing in use gets deleted.
- Using built-in tools like DISM and powercfg without breaking anything.
- Always asking before deleting something that can't come back.

## AI Usage

I used AI for a few parts of this project, mostly some of the PowerShell checks and debugging. I tested and adjusted everything myself on my own PC.

## License

This project is licensed under the [MIT License](LICENSE). You're free to use, modify, and share it, as long as the original copyright notice is kept.
