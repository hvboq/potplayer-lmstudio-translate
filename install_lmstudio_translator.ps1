param(
	[string]$SourcePath = "",
	[string]$DestinationPath = "C:\Program Files\DAUM\PotPlayer\Extension\Subtitle\Translate\SubtitleTranslate - LM Studio.as",
	[string]$LogPath = ""
)

$ErrorActionPreference = "Stop"

function Resolve-FileSystemPath {
	param(
		[string]$Path,
		[string]$Name
	)

	[System.Management.Automation.ProviderInfo]$provider = $null
	[System.Management.Automation.PSDriveInfo]$drive = $null
	$resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$provider, [ref]$drive)
	if ($null -eq $provider -or $provider.Name -ne "FileSystem" -or [string]::IsNullOrWhiteSpace($resolved)) {
		throw "$Name must resolve to a FileSystem path: $Path"
	}

	return $resolved
}

function Write-InstallLog {
	param(
		[string]$Path,
		[string[]]$Lines
	)

	$logDir = [System.IO.Path]::GetDirectoryName($Path)
	if (-not [string]::IsNullOrWhiteSpace($logDir) -and -not (Test-Path -LiteralPath $logDir -PathType Container)) {
		[System.IO.Directory]::CreateDirectory($logDir) | Out-Null
	}

	Set-Content -LiteralPath $Path -Value $Lines -Encoding UTF8 -Force
}

$canWriteLog = $false

try {
	if ([string]::IsNullOrWhiteSpace($LogPath)) {
		$LogPath = Join-Path -Path $PSScriptRoot -ChildPath "install_lmstudio_translator.log"
	}
	else {
		if ($LogPath.EndsWith("\") -or $LogPath.EndsWith("/")) {
			throw "Log path is a directory, expected a file path: $LogPath"
		}
		$LogPath = Resolve-FileSystemPath -Path $LogPath -Name "Log path"
	}

	if (Test-Path -LiteralPath $LogPath -PathType Container) {
		throw "Log path is a directory, expected a file path: $LogPath"
	}

	$logParent = [System.IO.Path]::GetDirectoryName($LogPath)
	if (-not [string]::IsNullOrWhiteSpace($logParent) -and (Test-Path -LiteralPath $logParent -PathType Leaf)) {
		throw "Log parent path points to an existing file: $logParent"
	}

	$canWriteLog = $true

	if ([string]::IsNullOrWhiteSpace($SourcePath)) {
		$SourcePath = Join-Path -Path $PSScriptRoot -ChildPath "SubtitleTranslate - LM Studio.as"
	}
	else {
		$SourcePath = Resolve-FileSystemPath -Path $SourcePath -Name "Source path"
	}

	if ([System.StringComparer]::OrdinalIgnoreCase.Equals($LogPath, $SourcePath)) {
		$canWriteLog = $false
		throw "Log path and source path must not refer to the same file: $LogPath"
	}

	if ([string]::IsNullOrWhiteSpace($DestinationPath)) {
		throw "Destination path must not be empty."
	}

	if ($DestinationPath.EndsWith("\") -or $DestinationPath.EndsWith("/")) {
		throw "Destination path is a directory, expected a file path: $DestinationPath"
	}

	$DestinationPath = Resolve-FileSystemPath -Path $DestinationPath -Name "Destination path"

	if ([System.StringComparer]::OrdinalIgnoreCase.Equals($LogPath, $DestinationPath)) {
		$canWriteLog = $false
		throw "Log path and destination path must not refer to the same file: $LogPath"
	}

	if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
		throw "Source file not found: $SourcePath"
	}

	if (Test-Path -LiteralPath $DestinationPath -PathType Container) {
		throw "Destination path is a directory, expected a file path: $DestinationPath"
	}

	$destinationDir = [System.IO.Path]::GetDirectoryName($DestinationPath)
	if ([string]::IsNullOrWhiteSpace($destinationDir) -or -not (Test-Path -LiteralPath $destinationDir -PathType Container)) {
		throw "Destination directory not found: $destinationDir"
	}

	if ([System.StringComparer]::OrdinalIgnoreCase.Equals($SourcePath, $DestinationPath)) {
		throw "Source and destination paths refer to the same file: $DestinationPath"
	}

	$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
	$baseBackupPath = "$DestinationPath.bak-codex-$timestamp"
	$backupPath = $baseBackupPath
	$backupSuffix = 1
	while (Test-Path -LiteralPath $backupPath) {
		$backupPath = "$baseBackupPath-$backupSuffix"
		$backupSuffix++
	}

	$backup = $null
	if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
		Copy-Item -LiteralPath $DestinationPath -Destination $backupPath -Force
		$backup = Get-Item -LiteralPath $backupPath
	}

	Copy-Item -LiteralPath $SourcePath -Destination $DestinationPath -Force

	$installed = Get-Item -LiteralPath $DestinationPath
	$lines = @(
		"OK",
		"Installed=$($installed.FullName)",
		"InstalledLength=$($installed.Length)",
		"InstalledLastWriteTime=$($installed.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))"
	)

	if ($null -ne $backup) {
		$lines += @(
			"Backup=$($backup.FullName)",
			"BackupLength=$($backup.Length)",
			"BackupLastWriteTime=$($backup.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))"
		)
	}
	else {
		$lines += "Backup=None"
	}

	Write-InstallLog -Path $LogPath -Lines $lines
	Write-Output ($lines -join [Environment]::NewLine)
	exit 0
}
catch {
	$originalError = $_
	$lines = @(
		"ERROR",
		$originalError.Exception.Message
	)

	if ($canWriteLog) {
		try {
			Write-InstallLog -Path $LogPath -Lines $lines
		}
		catch {
			Write-Warning "Failed to write install log '$LogPath': $($_.Exception.Message)"
		}
	}

	Write-Error $originalError
	exit 1
}
