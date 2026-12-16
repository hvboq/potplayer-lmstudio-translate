param(
	[string]$SourcePath = "",
	[string]$DestinationPath = "C:\Program Files\DAUM\PotPlayer\Extension\Subtitle\Translate\SubtitleTranslate - LM Studio.as",
	[string]$LogPath = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($SourcePath)) {
	$SourcePath = Join-Path -Path $PSScriptRoot -ChildPath "SubtitleTranslate - LM Studio.as"
}
else {
	$SourcePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($SourcePath)
}

if ([string]::IsNullOrWhiteSpace($LogPath)) {
	$LogPath = Join-Path -Path $PSScriptRoot -ChildPath "install_lmstudio_translator.log"
}
else {
	$LogPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($LogPath)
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

	Set-Content -LiteralPath $Path -Value $Lines -Encoding UTF8
}

try {
	if ([string]::IsNullOrWhiteSpace($DestinationPath)) {
		throw "Destination path must not be empty."
	}

	if ($DestinationPath.EndsWith("\") -or $DestinationPath.EndsWith("/")) {
		throw "Destination path is a directory, expected a file path: $DestinationPath"
	}

	$DestinationPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DestinationPath)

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

	try {
		Write-InstallLog -Path $LogPath -Lines $lines
	}
	catch {
		Write-Warning "Failed to write install log '$LogPath': $($_.Exception.Message)"
	}

	Write-Error $originalError
	exit 1
}
