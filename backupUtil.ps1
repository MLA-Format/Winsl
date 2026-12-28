#Requires -Version 7.6.1
<#
.SYNOPSIS
    System backup and restore utility for windows.

.DESCRIPTION
    Backs up the names of all installed software, as well as a export of all winget installed
    software. Also can restore all winget installed software via the backup.

.PARAMETER Backup
    Switch to perform a backup. Requires -Path.

.Parameter Restore
    Switch to restore a backup. Requires -Path.

.PARAMETER Path
    Acts as the source for a restore or the destination for a backup.

.PARAMETER MyFilesPath
    Acts as the source or destination where the my folder will be placed.

.EXAMPLE
    BackupUtil -Backup -Path "D:\Backups" -MyFilesPath "E:\myFiles"
 
.EXAMPLE
    BackupUtil -Restore -Path "D:\Backups\Backup_2025-01-15_120000" -MyFilesPath "D:\Users\myuser\myFolder"
#>

#Defining input parameters.
param (

    [Parameter(ParameterSetName = "Backup", Mandatory)]
    [switch]$Backup,

    [Parameter(ParameterSetName = "Restore", Mandatory)]
    [switch]$Restore,

    [Parameter(Mandatory)]
    [string]$Path,

    [Parameter(Mandatory)]
    [string]$MyFilesPath
)

#region backupWinget
#This function creates a backup of winget using the winget export feature.
function backupWinget {
    param (
        [string]$Path
    )

    $wingetBackupPath = Join-Path -Path $Path -ChildPath wingetBackup.json
    winget export -o $wingetBackupPath

    if ($LASTEXITCODE -ne 0) {
        Write-Error "Winget export failed with exit code $LASTEXITCODE"
        return
    }
}
#endregion


#region restoreWinget
#This function restores winget apps using a exported winget json file from a backup.
function restoreWinget {
    $wingetRestorePath = Join-Path -Path $Path -ChildPath wingetBackup.json
    winget import -i $wingetRestorePath

    if ($LASTEXITCODE -ne 0) {
        Write-Error "Winget import failed with exit code $LASTEXITCODE"
        return
    }
}
#endregion


#region backup
#This function creates a backup folder at the inputted folder path.
function backup {
    $datestamp = Get-Date -Format "MM-dd-yyyy"
    $backupPath = Join-Path -Path $Path -ChildPath "Backup_$datestamp"
 
    if (Test-Path $backupPath) {
        Remove-Item -Path $backupPath -Recurse -Force
    }

    New-Item -Path $backupPath -ItemType Directory

    backupWinget -Path $backupPath

    $myFilesBackupPath = Join-Path -Path $backupPath -ChildPath "myFiles.tar.gz"

    #Files are copied first, as tar.exe leaves other folders empty after a single unreadable file.
    $ErrorActionPreference = "Stop"
    $tempPath = Join-Path -Path $env:TEMP -ChildPath "Winsl_$(New-Guid)"
    robocopy (Convert-Path $MyFilesPath) $tempPath /E /R:1 /W:1 /XD $tempPath /NP /NFL /NDL
    $copyExitCode = $LASTEXITCODE

    #Hidden, system and read-only items would be left out of the archive, so reset them on the copy.
    Get-ChildItem $tempPath -Recurse -Force | ForEach-Object { $_.Attributes = "Normal" }
    $archive = [System.IO.Compression.GZipStream]::new((New-Item $myFilesBackupPath).Create(), [System.IO.Compression.CompressionMode]::Compress)
    try { [System.Formats.Tar.TarFile]::CreateFromDirectory($tempPath, $archive, $false) }
    finally {
        $archive.Dispose()
        Remove-Item $tempPath -Recurse -Force
    }

    $myInstalledAppsPath = Join-Path -Path $backupPath -ChildPath "installedApps.txt"
    Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* | Select DisplayName | Sort-Object DisplayName > $myInstalledAppsPath

    if ($copyExitCode -ge 8) {
        throw "Some files are missing from the backup, see the robocopy errors above."
    }
}
#endregion

#region restore
#This function restores a backup from the inputted folder path.
function restore {
    if (Test-Path $Path) {
        restoreWinget

        $myFileBackupPath = Join-Path -Path $Path -ChildPath "myFiles.tar.gz"
        $ErrorActionPreference = "Stop"
        $archive = [System.IO.Compression.GZipStream]::new((Get-Item $myFileBackupPath).OpenRead(), [System.IO.Compression.CompressionMode]::Decompress)
        try { [System.Formats.Tar.TarFile]::ExtractToDirectory($archive, (Convert-Path $MyFilesPath), $true) }
        finally { $archive.Dispose() }

        [System.Environment]::SetEnvironmentVariable(
            "PATH",
            $env:PATH + ";$MyFilesPath\scripts",
            [System.EnvironmentVariableTarget]::User
        )
    }
    else {
        Write-Error "No backup folder found."
        return
    }
}
#endregion

#region Main
if ($Backup) {
    backup
}
elseif ($Restore) {
    restore
}
Write-Output "Backup complete."
#endregion