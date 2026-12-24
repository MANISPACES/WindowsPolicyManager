# Windows Policy Manager v9.9

A batch script to manage Microsoft Store, wallpaper, lock screen and USB storage settings for all users of a Windows PC.

**Developer GitHub:** [manispaces](https://github.com/manispaces)

> [!WARNING]
> **Use this script at your own risk.** It changes Windows registry, security and service settings for all users. It is provided as is, with no warranty. The person running it is responsible for any data loss, lockout or downtime.
>
> This version has been checked only by reading and static checks. **It has not been run on Windows.** Test it on a virtual machine or spare PC first, and run it only on PCs you own or are authorised to manage.

## Features

- Blocks or restores Microsoft Store
- Locks or unlocks the desktop wallpaper
- Sets and controls the lock screen
- Blocks or allows USB storage drives
- Saves and restores backups, and keeps an activity log

## What's new in 9.9

- Graphical portable app (`WindowsPolicyManager.exe`)
- Backup status shown in the status section
- Unlocking now keeps a normal wallpaper for each user, to address a black screen after restart
- Windows Explorer is no longer force-closed after changes

## Graphical app

1. Run `WindowsPolicyManager.exe` and approve the administrator prompt. No installation is needed.
2. Click **Show status**, then **Save a backup**.
3. For your own wallpaper, click **Choose picture...** and then **Lock wallpaper** or **Block Store + lock wallpaper**. Without a picture, the Windows default is used.

The chosen picture is kept only until you close the app. An `image.jpg` beside the `.exe` is used automatically. The app needs .NET Framework 4.5 or later, which Windows 10 and 11 include. It is not code-signed, so Windows may warn about an unknown publisher. It unpacks its script into `C:\Program Files\WindowsPolicyManager`.

## Requirements

- Windows 10 or later, with PowerShell
- An administrator account
- Store blocking through AppLocker needs an up-to-date Windows. The lock screen picture and some policies may be ignored on Home or Pro editions.

## Files

| File | Needed | Purpose |
| --- | --- | --- |
| `WindowsPolicyManager.exe` | For the app | Graphical version, with the script built in |
| `WindowsPolicyManagerv9_9.bat` | For the menu or commands | The script |
| `WindowsPolicyManagerGUI.cs` | No | Source code of the app |
| `image.jpg` | Optional | Your wallpaper. A size matching the screen, such as 1920 x 1080, works best |
| `lock.jpg` | Optional | Your lock screen picture |

Keep them in the same local folder or USB drive, not a mapped network drive.

## Quick start

1. Save your open work.
2. Double-click the script and approve the administrator prompt.
3. Choose **11** to save a backup before changing anything.
4. Type an option number and press Enter. Type **Y** when asked to confirm.
5. Restart the PC after blocking or restoring the Store.

In the current status, green means open, red means locked or blocked, and yellow means the status could not be read.

The status section also shows **Backup**: SAVED with the latest backup name, or NOT SAVED.

## Menu options

| Option | What it does |
| --- | --- |
| 1 | Blocks Microsoft Store and locks the wallpaper (`image.jpg`, else the Windows default) |
| 2 | Unblocks the Store and unlocks the wallpaper |
| 3 | Blocks Microsoft Store only |
| 4 | Restores Microsoft Store |
| 6 | Locks the wallpaper only (`image.jpg`, else the Windows default) |
| 7 | Unlocks the wallpaper |
| 8 | Switches the lock screen change lock on or off |
| 9 | Switches USB storage between blocked and allowed |
| 10 | Shows all policy settings |
| 11 | Saves a backup |
| 12 | Shows the last 20 log entries |
| 13 | Refreshes policies and the desktop |
| 14 | Restarts the PC immediately |
| 15 | Restores a backup |
| 16 | Sets and locks `lock.jpg` as the lock screen picture |
| 17 | Removes the lock screen picture and its lock |
| 18 | Reapplies the locked wallpaper at every startup |
| 19 | Stops reapplying at startup |
| 0 | Exits |

## Common tasks

### Lock your own wallpaper

1. Put `image.jpg` beside the script.
2. Choose 6 and press Y. The picture fills the screen, so edges may be cropped if its shape differs.
3. Other users see it at their next sign-in.

To change the picture, replace `image.jpg` and choose 6 again.

### Set the lock screen picture

1. Put `lock.jpg` beside the script.
2. Choose 16 and press Y.
3. Lock or restart the PC to check it.

### Block USB drives

Choose 9 and confirm. A drive already plugged in may keep working until it is unplugged or the PC restarts.

## Command line use

Open Command Prompt as administrator and go to the script folder. For example:

```bat
WindowsPolicyManagerv9_9.bat /status
```

| Command | What it does |
| --- | --- |
| `/help` | Lists the commands |
| `/status` | Shows current status |
| `/block-all` | Blocks the Store and locks the wallpaper |
| `/unblock-all` | Unblocks the Store and unlocks the wallpaper |
| `/block-store`, `/restore-store` | Blocks or restores the Store |
| `/lock-wallpaper [path] [style]` | Locks a wallpaper. Styles: Fill, Fit, Stretch, Center, Tile, Span |
| `/unlock-wallpaper` | Unlocks the wallpaper |
| `/lock-screen`, `/unlock-screen` | Sets or removes the lock screen picture |
| `/block-usb`, `/allow-usb` | Blocks or allows USB storage |
| `/backup` | Saves a backup |
| `/restore-backup [folder]` | Restores a backup, the latest if no folder is given |
| `/enable-startup`, `/disable-startup` | Turns startup reapply on or off |

Most commands return 0 for success and 1 for failure.

## Backup and restore

Backups are saved in `C:\Program Files\WindowsPolicyManager\Backups`. They hold the settings this script manages, the local AppLocker rules and the locked pictures. They are **not** a full system backup.

To restore, choose 15, enter a folder name or press Enter for the latest, confirm, then restart. Restoring replaces the local AppLocker rules with those in the backup. A safety copy named `before-restore_...` is saved first. Only backups made by version 9.0 or later can be restored.

## Removing all restrictions

1. Choose 19 to stop startup reapply.
2. Choose 2 to unblock the Store and unlock the wallpaper.
3. Choose 17 to remove the lock screen picture.
4. If the status shows USB as blocked, choose 9.
5. Restart the PC and check the status.

## Cautions

- Sign out and back in if a wallpaper change does not appear straight away.
- Option 14 restarts without a delay.
- Domain or company management policies may override these settings.
- If you update the script, choose 18 again so startup uses the new copy.

## Troubleshooting

| Problem | What to try |
| --- | --- |
| `image.jpg` is not used | Check the name is not `image.jpg.jpg` and that it sits beside the script |
| Black background after unlocking | Run Unlock wallpaper once more, then restart |
| Wallpaper has not changed | Sign out and back in, or restart |
| Store still opens | Restart, then check option 10. Update Windows |
| Odd codes such as `[93m` | Untick **Use legacy console** in the window's Properties |
| A profile could not be updated | Sign that user out, then run the option again |

The log file is `C:\ProgramData\WindowsPolicyManager\PolicyManager.log`. Include it, the screen message and your Windows edition when reporting a problem.
