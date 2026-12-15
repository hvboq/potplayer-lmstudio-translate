param(
	[string]$SourcePath = "",
	[string]$DestinationPath = "C:\Program Files\DAUM\PotPlayer\Extension\Subtitle\Translate\SubtitleTranslate - LM Studio.as",
	[string]$LogPath = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($SourcePath)) {
	$SourcePath = Join-Path -Path $PSScriptRoot -ChildPath "SubtitleTranslate - LM Studio.as"
}

if ([string]::IsNullOrWhiteSpace($LogPath)) {
	$LogPath = Join-Path -Path $PSScriptRoot -ChildPath "install_lmstudio_translator.log"
}

try {
	$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
	$backupPath = "$DestinationPath.bak-codex-$timestamp"

	if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
		throw "Source file not found: $SourcePath"
	}

	if (Test-Path -LiteralPath $DestinationPath -PathType Container) {
		throw "Destination path is a directory, expected a file path: $DestinationPath"
	}

	$destinationDir = Split-Path -Path $DestinationPath -Parent
	if (-not [string]::IsNullOrWhiteSpace($destinationDir) -and -not (Test-Path -LiteralPath $destinationDir -PathType Container)) {
		throw "Destination directory not found: $destinationDir"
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

	Set-Content -LiteralPath $LogPath -Value $lines -Encoding UTF8
	Write-Output ($lines -join [Environment]::NewLine)
	exit 0
}
catch {
	$lines = @(
		"ERROR",
		$_.Exception.Message
	)

	Set-Content -LiteralPath $LogPath -Value $lines -Encoding UTF8
	Write-Error $_
	exit 1
}
