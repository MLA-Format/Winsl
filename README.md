# Winsl
A PowerShell backup and restore utility for Windows. Backs up a list of installed software and personal files so you can fully restore a machine after a reinstall.

## Requirements
- PowerShell 7.6.1+
- [Winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/)

## What It Backs Up
- **Winget packages** — exported as a `wingetBackup.json` file, ready to bulk-reinstall
- **Installed apps list** — a plain text list of installed software for reference when reinstalling non-winget apps (covers 64-bit system-wide installs only)
- **My Files** — compresses a folder of your choice into `myFiles.tar.gz`, following symlinks

## Usage
To use `winsl` from anywhere, add the folder containing `winsl.ps1` to your `PATH`. Otherwise, run it from that folder as `.\winsl`.

### Backup
```powershell
winsl -Backup -Path "D:\Backups" -MyFilesPath "C:\Users\You\myFiles"
```
Creates a timestamped folder at the given path (e.g. `D:\Backups\Backup_05-11-2026`) containing your winget export, installed apps list and compressed files.

- Running it again on the same day replaces that day's backup.
- Files that can't be read, such as ones locked by another app, are skipped. Each one is shown as an error, and the script ends with an error instead of `Backup complete.`
- Files are copied to your temp folder before being compressed, so you need enough free space there for a full uncompressed copy.

### Restore
```powershell
winsl -Restore -Path "D:\Backups\Backup_05-11-2026" -MyFilesPath "C:\Users\You\myFiles"
```
Reinstalls all winget packages from the backup, extracts your files to the given path, and adds a `scripts` subfolder to your user `PATH`.

The `-MyFilesPath` folder must already exist, and should be empty. The restore stops if it needs to overwrite a read-only file.

## Parameters
| Parameter | Description |
|---|---|
| `-Backup` | Run in backup mode |
| `-Restore` | Run in restore mode |
| `-Path` | Destination folder for a backup, or source folder for a restore |
| `-MyFilesPath` | Folder to back up, or destination to restore files to |

## Backup Folder Structure
```
Backup_MM-DD-YYYY/
├── wingetBackup.json
├── installedApps.txt
└── myFiles.tar.gz
```
