param(
	[string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($OutputDir)) {
	$OutputDir = Join-Path -Path $PSScriptRoot -ChildPath "dist"
}
else {
	$OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
}

if (Test-Path -LiteralPath $OutputDir -PathType Leaf) {
	throw "Output directory path points to an existing file: $OutputDir"
}

$packageName = "potplayer-lmstudio-translate"
$zipPath = Join-Path -Path $OutputDir -ChildPath "$packageName.zip"

$files = @(
	(Join-Path -Path $PSScriptRoot -ChildPath "SubtitleTranslate - LM Studio.as"),
	(Join-Path -Path $PSScriptRoot -ChildPath "install_lmstudio_translator.ps1"),
	(Join-Path -Path $PSScriptRoot -ChildPath "README.md"),
	(Join-Path -Path $PSScriptRoot -ChildPath "README.ko.md"),
	(Join-Path -Path $PSScriptRoot -ChildPath "LICENSE")
)

foreach ($file in $files) {
	if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
		throw "Required file not found: $file"
	}
}

[System.IO.Directory]::CreateDirectory($OutputDir) | Out-Null
Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = $null
try {
	$archive = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
	foreach ($file in $files) {
		$entryName = [System.IO.Path]::GetFileName($file)
		[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
	}
}
catch {
	if ($null -ne $archive) {
		$archive.Dispose()
		$archive = $null
	}
	Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
	throw
}
finally {
	if ($null -ne $archive) {
		$archive.Dispose()
	}
}

Get-Item -LiteralPath $zipPath | Select-Object FullName, Length, LastWriteTime
