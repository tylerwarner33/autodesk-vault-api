#Requires -Version 7.0

<#
.SYNOPSIS
	Copies the Vault API files into Source/Content/<version>/ from Autodesk installer files.

.DESCRIPTION
	Reads the release media of a Vault Client release, a Vault Client update, or both. Installs nothing and runs no
	Autodesk program. Extracts only the files that Packages.json names. The files stay byte for byte as Autodesk
	supplies them.

	- The release media gives the release (RTM) files. For 2025 and later it is the .7z archive of the direct
	  download. For older releases it is a .zip file of the installer media.
	- From 2027, the release media and each update can hold the complete files in .adix packages (ZIP files). An
	  update then needs no release media.
	- Before 2027, an update .exe holds Windows Installer patches (.msp). Most API files in a patch are binary
	  deltas (PA19). The script applies them to the RTM files of the release media with ApplyPatchToFileW, in the
	  sequence of the patches. A patch must target the RTM version or the result of the patch before it. The
	  updates of 2020 and 2021 are WiX Burn bundles, which hold the patch in an attached container.

	The script finds the Vault Client files in the release media by the one folder that holds all package DLLs of
	Packages.json, and the .msi in the nearest folder above it. So it does not need the folder names of the
	installer (ex. the administrative image calls the Explorer folder Exp). Read Docs/Autodesk-Installers.md for
	what is known and what is not.

	The Vault Client has no XML documentation. The Vault SDK has it. Give the folder of the XML files of the same
	release with -Documentation (ex. the bin\x64 folder of an installed Vault SDK). Without it, the packages have no
	XML documentation.

	Packages.json gives the target frameworks of each version. The import reads the target framework of the DLLs
	from the installer and writes them to Source/Content/<version>/<framework>/. A version with more than one
	framework (Vault 2025) also needs the DLLs of the other framework from -FrameworkFolder.

	A source can be a file or an https URL on an autodesk.com host. Read Docs/Autodesk-Installers.md for the links.

	Each .dll must have a valid Autodesk signature. The package version is <product year>.<update>.<patch>. It
	comes from the file version of the package DLLs (ex. 31.2.115.0 is 2026.2.0).

	Source/Content/ keeps two folders for each release: the RTM (<year>.0.0) and the newest update. An update import
	removes the older update folder, keeps the RTM folder, and stops if a newer update folder exists. An RTM import
	keeps the update folder.

	Needs Windows (Windows Installer and mspatcha.dll) and 7-Zip (7z.exe in PATH or in Program Files).

.PARAMETER Media
	The release media: a .7z archive (2025 and later) or a .zip file (older releases). A path or a URL. Not
	necessary with an update that holds the complete files.

.PARAMETER Update
	One or more Vault Client update .exe files. A path or a URL. An update with Windows Installer patches needs the
	release media (.7z or .zip), or -Base. Give more than one update for a hotfix that does not hold the update before
	it (ex. 2021.4 and 2021.4.1). The import applies the patches of all updates in their sequence.

.PARAMETER Base
	A folder with the RTM files of the release, in place of -Media. Use it for a release whose media the script
	cannot read. A delta of the update applies only to its exact RTM file, so a wrong base file stops the import.

.PARAMETER Documentation
	A folder with the XML documentation files of the Vault SDK of the same release (ex.
	"$env:ProgramFiles\Autodesk\Autodesk Vault 2026 SDK\bin\x64").

.PARAMETER FrameworkFolder
	One or more folders, each with the package DLLs of another framework of the same update (ex. the bin\x64\core
	folder of the Vault SDK 2025, which holds the .NET 8 DLLs). Each DLL must have a valid Autodesk signature, the
	update version of the installer files, and a framework of Packages.json for this version.

.PARAMETER MediaFrameworkFolder
	One or more folders in the release media (archive paths) with the package DLLs of another framework. The import
	takes each DLL from the first folder that holds it, applies the patches of the updates to it like to the client
	files, and checks it like the DLLs of -FrameworkFolder. Ex. for 2025, the .NET 8 DLLs of the Inventor add-in (9
	DLLs) and the Revit add-in (also Autodesk.Connectivity.JobProcessor.Extensibility.dll):
	'x64\CC\PD\ADSK\Plgin\INV\Cont', 'x64\CC\PD\ADSK\Plgin\REVIT\Cont'.

.PARAMETER Version
	Replaces the version that the script reads from the files. Use it for a hotfix (ex. 2026.2.1), because the
	file version gives no hotfix number.

.PARAMETER WorkFolder
	The folder for downloads and temporary files. The default is the temporary folder. The script removes its
	files from it at the end.

.PARAMETER Force
	Replaces a Source/Content/<version>/ folder that exists.

.EXAMPLE
	./Scripts/Import-VaultApi.ps1 -Media 'https://efulfillment.autodesk.com/…/Vault_Professional_Client_2026_….7z' -Update 'https://up1.autodesk.com/…/Vault_Professional_Client_2026.2_Update.exe'

.EXAMPLE
	./Scripts/Import-VaultApi.ps1 -Update 'https://up1.autodesk.com/…/Vault_Professional_Client_2027.2_Update.exe' -Documentation "$env:ProgramFiles\Autodesk\Autodesk Vault 2027 SDK\bin\x64"

.EXAMPLE
	./Scripts/Import-VaultApi.ps1 -Media "$env:USERPROFILE\Downloads\Vault_Client_2021.zip"

.EXAMPLE
	./Scripts/Import-VaultApi.ps1 -Media '…/Vault_Professional_Client_2025_….7z' -Update '…/Vault_Professional_Client_2025.4_Update.exe' -FrameworkFolder "$env:ProgramFiles\Autodesk\Autodesk Vault 2025 SDK\bin\x64\core" -Documentation "$env:ProgramFiles\Autodesk\Autodesk Vault 2025 SDK\bin\x64"
#>
[CmdletBinding()]
param(
	[string] $Media,

	[string[]] $Update,

	[string] $Base,

	[string] $Documentation,

	[string[]] $FrameworkFolder,

	[string[]] $MediaFrameworkFolder,

	[ValidatePattern('^\d{4}\.\d+\.\d+$')]
	[string] $Version,

	[string] $WorkFolder = [System.IO.Path]::GetTempPath(),

	[switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -Namespace VaultApi -Name MsPatch -MemberDefinition @'
[DllImport("mspatcha.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool ApplyPatchToFileW(string patchFileName, string oldFileName, string newFileName, uint applyOptionFlags);
'@

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$manifest = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Packages.json') -Raw | ConvertFrom-Json
$contentFolder = Join-Path $repositoryRoot 'Source' 'Content'

# The files to look for: each DLL, and the XML documentation of the Vault SDK when -Documentation gives it. Key finds the
# image of a file.
$wantedFiles = @(foreach ($package in $manifest.packages) {
		[pscustomobject]@{ Folder = $package.folder.Replace('/', '\'); Name = "$($package.assembly).dll"; Assembly = $package.assembly; Xml = $package.xml; Key = "$($package.assembly).dll" }
	})

# The same DLLs from -MediaFrameworkFolder: the DLLs of another framework in the release media (ex. the .NET 8 DLLs
# of the CAD add-ins of 2025). The updates patch them with the client files.
$mediaFrameworkFiles = @(if ($MediaFrameworkFolder) {
		foreach ($wantedFile in $wantedFiles) {
			[pscustomobject]@{ Folder = $wantedFile.Folder; Name = $wantedFile.Name; Assembly = $wantedFile.Assembly; Xml = $wantedFile.Xml; Key = "framework\$($wantedFile.Name)" }
		}
	})
$mediaFiles = @($wantedFiles) + @($mediaFrameworkFiles)

# The first package finds the Vault Client tree in an installer.
$anchorFile = $wantedFiles[0]

# All package DLLs are in one folder of the Vault Client. The release media can give it another name (ex. Exp, the
# source name of Explorer in the .msi), so the media tree uses the client folder of an image.
$packageFolders = @($wantedFiles.Folder | Sort-Object -Unique)
if ($packageFolders.Count -ne 1) {
	throw "The packages of Packages.json must have one folder, and have $($packageFolders -join ', ')."
}

# An image is an administrative image in the release media. The tree of the release media in the work folder is
# <media>\<MediaRoot>\<InstallRoot>\<ClientFolder>\<file>. MediaRoot is the folder of the .msi (ex. x64\CC),
# InstallRoot is the path of the install folder in the image (ex. PF\ADSK\Vault), and ClientFolder is the folder of the
# package DLLs in it (ex. Exp). Msi is the archive entry of the .msi. The script reads them from the release media.
# Most releases have one image. 2024 has two: ClientCore.msi has 8 package DLLs, and VaultPro.msi has the 2 Explorer
# DLLs. An .adix package or -Base uses the default image, without an .msi.
function New-MediaImage([string] $MediaRoot, [string] $InstallRoot, [string] $ClientFolder, [string] $Msi) {
	# A [string] parameter makes $null an empty string. Msi is $null when there is no .msi.
	[pscustomobject]@{ MediaRoot = $MediaRoot; InstallRoot = $InstallRoot; ClientFolder = $ClientFolder; Msi = $Msi ? $Msi : $null }
}
$script:defaultImage = New-MediaImage 'x64\VAULT' 'PF' $anchorFile.Folder $null

# The image of each wanted file, by its Key. A file that is not in it is in the default image.
$script:fileImages = @{}

function Get-SevenZip {
	$sevenZipCommand = Get-Command 7z -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($sevenZipCommand) {
		return $sevenZipCommand.Source
	}

	$defaultPath = Join-Path $env:ProgramFiles '7-Zip' '7z.exe'
	if (Test-Path -LiteralPath $defaultPath) {
		return $defaultPath
	}

	throw '7-Zip is necessary. Install it, or put 7z.exe in PATH.'
}

function Invoke-SevenZip([string[]] $Arguments) {
	$output = & $script:sevenZip @Arguments 2>&1
	if ($LASTEXITCODE -ne 0) {
		throw "7-Zip failed ($LASTEXITCODE): $($output -join [Environment]::NewLine)"
	}

	return $output
}

function Get-ArchiveEntry([string] $Archive) {
	# The technical listing has one "Path = " line for each entry. The first one is the archive itself.
	Invoke-SevenZip @('l', '-slt', '-ba', $Archive) |
		Where-Object { $_ -like 'Path = *' } |
		ForEach-Object { $_.Substring(7) }
}

function Test-Url([string] $Value) {
	$Value -match '^[a-z]+://'
}

function Assert-AutodeskUri([uri] $Uri) {
	if ($Uri.Scheme -ne 'https' -or -not ($Uri.Host -eq 'autodesk.com' -or $Uri.Host.EndsWith('.autodesk.com'))) {
		throw "'$Uri' is not an https URL on an autodesk.com host."
	}
}

function Get-SourceFile([string] $Source, [string] $DownloadFolder) {
	if (-not (Test-Url $Source)) {
		return (Resolve-Path -LiteralPath $Source).ProviderPath
	}

	$sourceUri = [uri] $Source
	Assert-AutodeskUri $sourceUri

	$downloadPath = Join-Path $DownloadFolder ([System.IO.Path]::GetFileName($sourceUri.AbsolutePath))
	Write-Host "Download $($sourceUri.AbsoluteUri)"

	# The script follows the redirects itself, so each host gets the same check. The total time has no limit, but a
	# connection that sends no data for $idleTimeout stops the download.
	$idleTimeout = [timespan]::FromMinutes(2)
	$httpHandler = [System.Net.Http.SocketsHttpHandler]::new()
	$httpHandler.AllowAutoRedirect = $false
	$httpHandler.ConnectTimeout = [timespan]::FromMinutes(1)
	$httpClient = [System.Net.Http.HttpClient]::new($httpHandler)
	$httpClient.Timeout = [System.Threading.Timeout]::InfiniteTimeSpan
	$httpResponse = $null
	$cancellation = [System.Threading.CancellationTokenSource]::new()

	try {
		for ($redirectCount = 0; ; $redirectCount++) {
			$cancellation.CancelAfter($idleTimeout)
			$httpResponse = $httpClient.GetAsync($sourceUri, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $cancellation.Token).GetAwaiter().GetResult()
			$statusCode = [int] $httpResponse.StatusCode
			if ($statusCode -lt 300 -or $statusCode -ge 400) {
				break
			}

			$redirectLocation = $httpResponse.Headers.Location
			$httpResponse.Dispose()
			$httpResponse = $null
			if (-not $redirectLocation -or $redirectCount -ge 10) {
				throw "'$Source' gives more than 10 redirects, or a redirect without a location."
			}

			$sourceUri = $redirectLocation.IsAbsoluteUri ? $redirectLocation : [uri]::new($sourceUri, $redirectLocation)
			Assert-AutodeskUri $sourceUri
		}

		$null = $httpResponse.EnsureSuccessStatusCode()
		$expectedLength = $httpResponse.Content.Headers.ContentLength
		$responseStream = $httpResponse.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
		$fileStream = [System.IO.File]::Create($downloadPath)
		try {
			$buffer = [byte[]]::new(1MB)
			while ($true) {
				$cancellation.CancelAfter($idleTimeout)
				$bytesRead = $responseStream.ReadAsync($buffer, 0, $buffer.Length, $cancellation.Token).GetAwaiter().GetResult()
				if ($bytesRead -eq 0) {
					break
				}
				$fileStream.Write($buffer, 0, $bytesRead)
			}
			$bytesWritten = $fileStream.Length
		}
		finally {
			$fileStream.Dispose()
			$responseStream.Dispose()
		}

		if ($null -ne $expectedLength -and $bytesWritten -ne $expectedLength) {
			throw "The download of '$Source' stopped at $bytesWritten of $expectedLength bytes."
		}
	}
	catch {
		if ($cancellation.IsCancellationRequested) {
			throw "The download of '$Source' received no data for $($idleTimeout.TotalMinutes) minutes."
		}
		throw
	}
	finally {
		if ($httpResponse) {
			$httpResponse.Dispose()
		}
		$cancellation.Dispose()
		$httpClient.Dispose()
	}

	return $downloadPath
}

function Get-FileVersion([string] $Path) {
	$versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
	[version]::new($versionInfo.FileMajorPart, $versionInfo.FileMinorPart, $versionInfo.FileBuildPart, $versionInfo.FilePrivatePart)
}

# The target framework of a DLL, from its TargetFrameworkAttribute (ex. ".NETCoreApp,Version=v8.0").
function Get-DllFramework([string] $Path) {
	$fileText = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($Path))
	$frameworkNames = @([regex]::Matches($fileText, '\.NET(Framework|CoreApp),Version=v\d+(\.\d+){1,2}') | ForEach-Object Value | Sort-Object -Unique)
	if ($frameworkNames.Count -ne 1) {
		throw "'$(Split-Path -Leaf $Path)' must name one target framework, and names $($frameworkNames.Count): $($frameworkNames -join ', ')."
	}

	return $frameworkNames[0]
}

# The framework of Packages.json for a target framework of a DLL. A .NET Framework DLL goes to the .NET Framework
# folder of the version when the DLL needs that framework or an older one (ex. a v4.7 DLL to net47). A .NET DLL goes
# only to the folder of its own version (ex. a v8.0 DLL to net8.0).
function Resolve-PackageFramework([string] $DllFramework, [string[]] $Frameworks, [string] $PackageVersion) {
	$null = $DllFramework -match 'Version=v(?<version>[\d.]+)$'
	$dllVersion = [version] $Matches.version

	if ($DllFramework.StartsWith('.NETCoreApp')) {
		$packageFramework = "net$($dllVersion.Major).$($dllVersion.Minor)"
		$matchingFrameworks = @($Frameworks | Where-Object { $_ -eq $packageFramework })
	}
	else {
		# net47 is 4.7, and net472 is 4.7.2.
		$matchingFrameworks = @($Frameworks | Where-Object {
				$_ -match '^net(?<digits>4\d+)$' -and [version] ($Matches.digits.ToCharArray() -join '.') -ge $dllVersion
			})
	}

	if ($matchingFrameworks.Count -ne 1) {
		throw "The DLLs are $DllFramework. Packages.json gives $($Frameworks -join ', ') for Vault $PackageVersion. Correct Packages.json, or give the DLLs of the correct framework."
	}

	return $matchingFrameworks[0]
}

# Copies the package DLLs of a folder into Staging\<framework>\, after the same checks as the DLLs of the installer.
function Copy-FrameworkFolder([string] $SourceFolder, [string[]] $Frameworks, [string] $PackageVersion, [version] $InstallerVersion, [string] $StagingFolder) {
	$folderFrameworks = @(foreach ($wantedFile in $wantedFiles) {
			$sourcePath = Join-Path $SourceFolder $wantedFile.Name
			if (-not (Test-Path -LiteralPath $sourcePath)) {
				throw "'$SourceFolder' does not contain $($wantedFile.Name)."
			}

			Assert-AutodeskSignature $sourcePath
			$sourceVersion = Get-FileVersion $sourcePath
			if ($sourceVersion.Major -ne $InstallerVersion.Major -or $sourceVersion.Minor -ne $InstallerVersion.Minor) {
				throw "'$sourcePath' is $sourceVersion. The installer files are $InstallerVersion, so it is not from the same update."
			}
			if ($sourceVersion -ne $InstallerVersion) {
				Write-Warning "'$sourcePath' is $sourceVersion, and the installer files are $InstallerVersion."
			}

			Resolve-PackageFramework (Get-DllFramework $sourcePath) $Frameworks $PackageVersion
		})

	$packageFrameworks = @($folderFrameworks | Sort-Object -Unique)
	if ($packageFrameworks.Count -ne 1) {
		throw "The DLLs of '$SourceFolder' are for more than one framework: $($packageFrameworks -join ', ')."
	}

	$targetFolder = Join-Path $StagingFolder $packageFrameworks[0]
	if (Test-Path -LiteralPath $targetFolder) {
		throw "Two sources give the $($packageFrameworks[0]) DLLs. '$SourceFolder' is one of them."
	}

	$null = New-Item -ItemType Directory -Path $targetFolder
	foreach ($wantedFile in $wantedFiles) {
		Copy-Item -LiteralPath (Join-Path $SourceFolder $wantedFile.Name) -Destination (Join-Path $targetFolder $wantedFile.Name)
	}

	return $packageFrameworks[0]
}

function Get-FileImage([pscustomobject] $WantedFile) {
	$script:fileImages[$WantedFile.Key] ?? $script:defaultImage
}

# The path of a wanted file under the MediaRoot of its image (ex. PF\ADSK\Vault\Exp\<file>), as the File table of the
# .msi gives it.
function Get-InstallPath([pscustomobject] $WantedFile) {
	$image = Get-FileImage $WantedFile
	"$($image.InstallRoot)\$($image.ClientFolder)\$($WantedFile.Name)"
}

# The full path of a wanted file in the release media tree.
function Get-TreePath([string] $MediaTree, [pscustomobject] $WantedFile) {
	Join-Path $MediaTree (Get-FileImage $WantedFile).MediaRoot (Get-InstallPath $WantedFile)
}

# A file in a patch cabinet is a binary delta (PA19) or a complete file.
function Test-PatchDelta([string] $Path) {
	$header = [byte[]]::new(4)
	$fileStream = [System.IO.File]::OpenRead($Path)
	try {
		$bytesRead = $fileStream.Read($header, 0, 4)
	}
	finally {
		$fileStream.Dispose()
	}

	$bytesRead -eq 4 -and [System.Text.Encoding]::ASCII.GetString($header) -eq 'PA19'
}

function Assert-AutodeskSignature([string] $Path) {
	$signature = Get-AuthenticodeSignature -LiteralPath $Path
	$isAutodesk = $signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'O="Autodesk, Inc\."'

	if (-not $isAutodesk) {
		throw "'$(Split-Path -Leaf $Path)' does not have a valid Autodesk signature (status: $($signature.Status))."
	}
}

# Windows Installer through its COM API. The database opens read only.
function Get-MsiRows([string] $DatabasePath, [string] $Query) {
	$installer = New-Object -ComObject WindowsInstaller.Installer
	$database = $installer.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $installer, @($DatabasePath, 0))
	$view = $database.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $database, @($Query))
	$null = $view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $null)

	try {
		while ($record = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, $null)) {
			$columnCount = $record.GetType().InvokeMember('FieldCount', 'GetProperty', $null, $record, $null)
			, @(foreach ($column in 1..$columnCount) {
					$record.GetType().InvokeMember('StringData', 'GetProperty', $null, $record, @([int] $column))
				})
		}
	}
	finally {
		$null = $view.GetType().InvokeMember('Close', 'InvokeMethod', $null, $view, $null)
		$null = [System.Runtime.InteropServices.Marshal]::ReleaseComObject($view)
		$null = [System.Runtime.InteropServices.Marshal]::ReleaseComObject($database)
	}
}

# One row for each target product of the patch. A patch can target more than one product (ex. the client patch of
# 2022.6 targets the client of each Vault edition), with one sequence for each patch family.
function Get-PatchInfo([string] $Path) {
	$installer = New-Object -ComObject WindowsInstaller.Installer
	$patchXml = [xml] $installer.GetType().InvokeMember('ExtractPatchXMLData', 'InvokeMethod', $null, $installer, @($Path))
	$sequence = @($patchXml.MsiPatch.SequenceData | ForEach-Object { [version] $_.Sequence } | Sort-Object -Descending)[0]

	foreach ($targetProduct in $patchXml.MsiPatch.TargetProduct) {
		[pscustomobject]@{
			Path           = $Path
			Name           = Split-Path -Leaf $Path
			ProductCode    = $targetProduct.TargetProductCode.'#text'
			TargetVersion  = [version] $targetProduct.TargetVersion.'#text'
			UpdatedVersion = $targetProduct['UpdatedVersion'] ? [version] $targetProduct.UpdatedVersion : $null
			Sequence       = $sequence
		}
	}
}

# Windows Installer compares the target version by major, minor, and build (MajorMinorUpdate).
function Test-SameBuild([version] $FirstVersion, [version] $SecondVersion) {
	$FirstVersion.Major -eq $SecondVersion.Major -and $FirstVersion.Minor -eq $SecondVersion.Minor -and $FirstVersion.Build -eq $SecondVersion.Build
}

# The File key of each wanted file of an image. A patch cabinet names its files by these keys. The same file name can
# occur in more than one folder, so the key comes from the folder of the File, Component, and Directory tables.
function Get-FileKeys([string] $MsiPath, [pscustomobject[]] $ImageFiles) {
	$directories = @{}
	foreach ($directoryRow in Get-MsiRows $MsiPath 'SELECT `Directory`,`Directory_Parent`,`DefaultDir` FROM `Directory`') {
		# DefaultDir is "[short|]long", or "target:source". The administrative image uses the source name.
		$sourceName = ($directoryRow[2] -split ':')[-1]
		$directories[$directoryRow[0]] = @{ Parent = $directoryRow[1]; Name = ($sourceName -split '\|')[-1] }
	}

	$components = @{}
	foreach ($componentRow in Get-MsiRows $MsiPath 'SELECT `Component`,`Directory_` FROM `Component`') {
		$components[$componentRow[0]] = $componentRow[1]
	}

	$fileKeysByPath = @{}
	foreach ($fileRow in Get-MsiRows $MsiPath 'SELECT `File`,`Component_`,`FileName` FROM `File`') {
		$fileName = ($fileRow[2] -split '\|')[-1]
		if ($fileName -notin $wantedFiles.Name) {
			continue
		}

		$pathParts = @()
		$directoryId = $components[$fileRow[1]]
		while ($directoryId -and $directories.ContainsKey($directoryId)) {
			$directoryEntry = $directories[$directoryId]
			if ($directoryEntry.Parent -and $directoryEntry.Name -ne '.') {
				$pathParts = , $directoryEntry.Name + $pathParts
			}
			$directoryId = $directoryEntry.Parent
		}

		$filePath = (($pathParts + $fileName) -join '\')
		if ($fileKeysByPath.ContainsKey($filePath)) {
			throw "$(Split-Path -Leaf $MsiPath) has more than one file at '$filePath'."
		}

		$fileKeysByPath[$filePath] = $fileRow[0]
	}

	$wantedFileKeys = @{}
	foreach ($wantedFile in $ImageFiles) {
		$filePath = Get-InstallPath $wantedFile
		if ($fileKeysByPath.ContainsKey($filePath)) {
			$wantedFileKeys[$filePath] = $fileKeysByPath[$filePath]
		}
	}

	return $wantedFileKeys
}

# An archive with the complete files in .adix packages (2027 and later). Older archives can also hold an .adix of
# another component (ex. x64\dwgviewr\dwgviewr.adix in the 2024.5.2 update), so an archive with Windows Installer
# packages or patches is not one.
function Test-AdixArchive([string] $ArchivePath) {
	$archiveEntries = @(Get-ArchiveEntry $ArchivePath)
	@($archiveEntries | Where-Object { $_ -match '\.adix$' }).Count -gt 0 -and
		@($archiveEntries | Where-Object { $_ -match '\.(msi|msp)$' }).Count -eq 0
}

function Get-AdixEntry([string] $ArchivePath) {
	@(Get-ArchiveEntry $ArchivePath | Where-Object { $_ -match '\.adix$' })
}

# An .adix package is a ZIP with the complete files under VFS\ProgramFilesX64\Autodesk\<product folder>\. Extracts
# the wanted files of the first package that holds them to the release media tree. The package that holds the
# Vault Client files is not known yet, so the script reads each package, the packages with "Client" in the name
# first.
function Expand-AdixPackage([string] $ArchivePath, [string] $OutputFolder, [string] $WorkPath) {
	$adixEntries = @(Get-AdixEntry $ArchivePath | Sort-Object { $_ -notmatch 'Client' }, { $_ })
	$anchorPath = "$($anchorFile.Folder)\$($anchorFile.Name)"

	foreach ($adixEntry in $adixEntries) {
		$packageFolder = Join-Path $WorkPath 'adix' ([guid]::NewGuid().ToString('N'))
		$null = Invoke-SevenZip @('e', $ArchivePath, "-o$packageFolder", '-y', $adixEntry)
		$packagePath = Join-Path $packageFolder (Split-Path -Leaf $adixEntry)

		$zipArchive = [System.IO.Compression.ZipFile]::OpenRead($packagePath)
		try {
			# The entry names are URL encoded (ex. %20 for a space). The product folder is ex. "Vault Client 2027".
			$entriesByPath = @{}
			foreach ($zipEntry in $zipArchive.Entries) {
				$decodedPath = [uri]::UnescapeDataString($zipEntry.FullName).Replace('/', '\')
				if ($decodedPath -match '^VFS\\ProgramFilesX64\\Autodesk\\[^\\]*Vault[^\\]*\\(.+)$') {
					if ($entriesByPath.ContainsKey($Matches[1])) {
						throw "$(Split-Path -Leaf $adixEntry) holds more than one '$($Matches[1])'."
					}
					$entriesByPath[$Matches[1]] = $zipEntry
				}
			}

			if (-not $entriesByPath.ContainsKey($anchorPath)) {
				continue
			}

			Write-Host "Read the files of $adixEntry"
			foreach ($wantedFile in $wantedFiles) {
				$matchingEntry = $entriesByPath["$($wantedFile.Folder)\$($wantedFile.Name)"]
				if ($matchingEntry) {
					# The destination name comes from Packages.json, never from the zip entry.
					$targetPath = Get-TreePath $OutputFolder $wantedFile
					$null = New-Item -ItemType Directory -Force (Split-Path $targetPath)
					[System.IO.Compression.ZipFileExtensions]::ExtractToFile($matchingEntry, $targetPath)
				}
			}
			return
		}
		finally {
			$zipArchive.Dispose()
			Remove-Item -LiteralPath $packageFolder -Recurse -Force -ErrorAction SilentlyContinue
		}
	}

	throw "No .adix package of '$(Split-Path -Leaf $ArchivePath)' holds $anchorPath. Packages: $($adixEntries -join ', ')."
}

# Finds the image of each wanted file in the archive listing, and returns the .msi entries. The client folder is the
# one folder that holds all package DLLs. If no folder holds all of them (2024), it is the set of folders with the same
# name that together hold each package DLL one time. The CAD and Office add-ins in the media hold only some of them,
# and often the same ones. MediaRoot is the nearest folder above a client folder with one .msi. Ex.
# x64\CC\PF\ADSK\Vault\Exp\<file> and x64\CC\ClientCore.msi give x64\CC, PF\ADSK\Vault, and Exp. The image uses the
# source names of the .msi (ex. Exp for Explorer), so the script does not use the folder of Packages.json here.
function Find-MediaTree([string[]] $ArchiveEntries) {
	$wantedNames = @($wantedFiles.Name)
	# A PowerShell hashtable ignores the case of its keys, as Windows does.
	$namesByLeaf = @{}
	foreach ($wantedName in $wantedNames) {
		$namesByLeaf[$wantedName] = $wantedName
	}

	$filesByFolder = @{}
	foreach ($archiveEntry in $ArchiveEntries) {
		$matchingName = $namesByLeaf[(Split-Path -Leaf $archiveEntry)]
		if ($matchingName) {
			$entryFolder = Split-Path $archiveEntry
			$filesByFolder[$entryFolder] = @($filesByFolder[$entryFolder] | Where-Object { $_ }) + $matchingName
		}
	}

	$fullFolders = @($filesByFolder.Keys | Where-Object { $filesByFolder[$_].Count -eq $wantedNames.Count })
	if ($fullFolders.Count -gt 1) {
		throw "The release media has more than one folder with all package DLLs: $($fullFolders -join ', ')."
	}

	$clientFolders = $fullFolders
	if ($fullFolders.Count -eq 0) {
		$folderSets = @($filesByFolder.Keys | Group-Object { Split-Path -Leaf $_ } | Where-Object {
				$setNames = @($_.Group | ForEach-Object { $filesByFolder[$_] })
				$setNames.Count -eq $wantedNames.Count -and @($setNames | Sort-Object -Unique).Count -eq $wantedNames.Count
			})
		if ($folderSets.Count -ne 1) {
			throw "The release media must hold one folder, or one set of folders with the same name, with each package DLL one time. It holds $($folderSets.Count) sets: $(($folderSets | ForEach-Object { $_.Group -join ' + ' }) -join '; ')."
		}
		$clientFolders = @($folderSets[0].Group | Sort-Object)
	}

	$msiEntries = @(foreach ($clientFolder in $clientFolders) {
			$image = Find-FolderImage $ArchiveEntries $clientFolder
			foreach ($fileName in $filesByFolder[$clientFolder]) {
				$script:fileImages[$fileName] = $image
			}
			Write-Host "$($filesByFolder[$clientFolder].Count) package DLLs are in $clientFolder, with $($image.Msi)."
			$image.Msi
		})

	# Each DLL of -MediaFrameworkFolder comes from the first folder that holds it (ex. the Inventor add-in has 9, and
	# the Revit add-in also has Autodesk.Connectivity.JobProcessor.Extensibility.dll).
	foreach ($mediaFrameworkFile in $mediaFrameworkFiles) {
		$sourceFolder = $MediaFrameworkFolder | Where-Object { $filesByFolder[$_] -contains $mediaFrameworkFile.Name } | Select-Object -First 1
		if (-not $sourceFolder) {
			throw "No folder of -MediaFrameworkFolder holds $($mediaFrameworkFile.Name). The folders hold: $(($MediaFrameworkFolder | ForEach-Object { "$_ ($(@($filesByFolder[$_]).Count))" }) -join ', ')."
		}
		$image = Find-FolderImage $ArchiveEntries $sourceFolder
		$script:fileImages[$mediaFrameworkFile.Key] = $image
		$msiEntries += $image.Msi
	}
	if ($mediaFrameworkFiles.Count -gt 0) {
		Write-Host "The DLLs of the other framework are in $(($mediaFrameworkFiles | Group-Object { (Get-FileImage $_).MediaRoot + '\' + (Get-InstallPath $_ | Split-Path) } | ForEach-Object { "$($_.Name) ($($_.Count))" }) -join ', ')."
	}

	return @($msiEntries | Sort-Object -Unique)
}

# The image of a folder of the release media: the nearest folder above it with one .msi is MediaRoot.
function Find-FolderImage([string[]] $ArchiveEntries, [string] $Folder) {
	$folderParts = $Folder.Split('\')
	for ($rootLength = $folderParts.Count - 2; $rootLength -ge 1; $rootLength--) {
		$rootFolder = $folderParts[0..($rootLength - 1)] -join '\'
		$rootMsiEntries = @($ArchiveEntries | Where-Object { $_ -match '\.msi$' -and (Split-Path $_) -eq $rootFolder })
		if ($rootMsiEntries.Count -gt 1) {
			throw "The release media has more than one .msi in $($rootFolder): $($rootMsiEntries -join ', ')."
		}
		if ($rootMsiEntries.Count -eq 1) {
			return New-MediaImage $rootFolder ($folderParts[$rootLength..($folderParts.Count - 2)] -join '\') $folderParts[-1] $rootMsiEntries[0]
		}
	}

	throw "No folder above '$Folder' holds an .msi, so it is not in an administrative image."
}

# Extracts the wanted files and the .msi of the release media to the release media tree.
function Expand-Media([string] $MediaPath, [string] $OutputFolder, [string] $WorkPath) {
	$extension = [System.IO.Path]::GetExtension($MediaPath)

	if ($extension -eq '.7z' -and (Test-AdixArchive $MediaPath)) {
		Expand-AdixPackage $MediaPath $OutputFolder $WorkPath
		return
	}

	if ($extension -notin '.7z', '.zip') {
		throw "'$MediaPath' is not a .7z or .zip release media."
	}

	# A .7z and a .zip (the installer media of 2020 to 2024) hold the same administrative image. The .zip can have a
	# top folder (ex. Vault_Professional_Client_2020\x64\VP\...), which becomes part of MediaRoot.
	$archiveEntries = @(Get-ArchiveEntry $MediaPath)
	$msiEntries = @(Find-MediaTree $archiveEntries)
	$fileEntries = @($mediaFiles | ForEach-Object { "$((Get-FileImage $_).MediaRoot)\$(Get-InstallPath $_)" })
	$null = Invoke-SevenZip (@('x', $MediaPath, "-o$OutputFolder", '-y') + $msiEntries + $fileEntries)
}

# Replaces a file with the result of the patch. The candidates are the cabinet files for it: a delta (PA19) applies only
# to its exact base file, so the first delta that applies is the correct one. With no delta, one complete file must
# be there.
function Update-PatchedFile([string[]] $CandidateFiles, [string] $TargetFile, [string] $FilePath, [string] $PatchName) {
	if ($CandidateFiles.Count -eq 0) {
		# The patch does not change this file.
		return
	}

	$deltaFiles = @($CandidateFiles | Where-Object { Test-PatchDelta $_ })
	$newTargetFile = "$TargetFile.new"
	$win32Error = 0
	foreach ($deltaFile in $deltaFiles) {
		if ([VaultApi.MsPatch]::ApplyPatchToFileW($deltaFile, $TargetFile, $newTargetFile, 0)) {
			Move-Item -LiteralPath $newTargetFile -Destination $TargetFile -Force
			return
		}
		$win32Error = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
	}
	if ($deltaFiles.Count -gt 0) {
		throw "No delta of $PatchName applies to '$FilePath' (Win32 error $win32Error). The base file is not the file that the patch targets."
	}

	$completeFiles = @($CandidateFiles | Where-Object { -not (Test-PatchDelta $_) })
	if ($completeFiles.Count -gt 1) {
		throw "$PatchName holds more than one complete '$(Split-Path -Leaf $FilePath)', and no delta for it."
	}
	Copy-Item -LiteralPath $completeFiles[0] -Destination $TargetFile -Force
}

# Extracts the patches of a WiX Burn bundle (the updates of 2020 and 2021) and returns their paths. 7-Zip sees only the
# cabinet of the setup program, which holds the Burn manifest as entry 0. The manifest names each patch payload (ex.
# a0 is "Autodesk Vault 2020.3.8 Update (Client).msp") and the attached container that holds it. The container is a
# cabinet at the end of the .exe, which 7-Zip finds with the -t# (embedded archives) type. Returns nothing for an
# update that is not a Burn bundle.
function Expand-BurnPatch([string] $UpdatePath, [string] $PatchFolder, [string] $WorkPath) {
	$burnFolder = Join-Path $WorkPath 'burn'
	if ('0' -notin @(Get-ArchiveEntry $UpdatePath)) {
		return
	}
	$null = Invoke-SevenZip @('e', $UpdatePath, "-o$burnFolder", '-y', '0')

	$burnManifest = ([xml] (Get-Content -LiteralPath (Join-Path $burnFolder '0') -Raw)).BurnManifest
	if (-not $burnManifest) {
		return
	}

	$patchPayloads = @($burnManifest.Payload | Where-Object { $_.Packaging -eq 'embedded' -and $_.FilePath -match '\.msp$' })
	if ($patchPayloads.Count -eq 0) {
		return
	}

	# The pieces of the .exe: the setup program, its cabinet, and each attached container. A container has the size
	# that the manifest gives.
	$containerFolder = Join-Path $burnFolder 'containers'
	$null = Invoke-SevenZip @('e', '-t#', $UpdatePath, "-o$containerFolder", '-y', '*.cab')
	$null = New-Item -ItemType Directory -Force $PatchFolder

	foreach ($patchPayload in $patchPayloads) {
		$container = @($burnManifest.Container | Where-Object Id -EQ $patchPayload.Container)
		$containerFiles = @(Get-ChildItem -LiteralPath $containerFolder -Filter '*.cab' -File | Where-Object Length -EQ ([long] $container[0].FileSize))
		if ($container.Count -ne 1 -or $containerFiles.Count -ne 1) {
			throw "$(Split-Path -Leaf $UpdatePath) has no single container '$($patchPayload.Container)' of $($container[0].FileSize) bytes for $($patchPayload.FilePath)."
		}

		$null = Invoke-SevenZip @('e', $containerFiles[0].FullName, "-o$burnFolder", '-y', $patchPayload.SourcePath)
		# The patch name comes from the manifest. Only its leaf is used.
		$patchPath = Join-Path $PatchFolder (Split-Path -Leaf $patchPayload.FilePath)
		Move-Item -LiteralPath (Join-Path $burnFolder $patchPayload.SourcePath) -Destination $patchPath

		# The manifest is in the signed .exe, and gives the SHA-1 hash of each payload.
		$patchHash = (Get-FileHash -LiteralPath $patchPath -Algorithm SHA1).Hash
		if ($patchHash -ne $patchPayload.Hash) {
			throw "$($patchPayload.FilePath) has the hash $patchHash. The Burn manifest gives $($patchPayload.Hash)."
		}
		$patchPath
	}
}

# Extracts the patches of each update .exe, and returns their paths. Ex. x64\Client\VaultClient.2024.5.msp. With an
# .msi, each patch: the product code of the .msi selects them, and the language pack patches are for other products.
# Without it, only the patches outside the language folders.
function Expand-UpdatePatch([string[]] $UpdatePaths, [bool] $HasMsi, [string] $WorkPath) {
	$patchPattern = $HasMsi ? '\.msp$' : '^x64\\[^\\]+\\[^\\]+\.[\d.]+\.msp$'

	for ($updateIndex = 0; $updateIndex -lt $UpdatePaths.Count; $updateIndex++) {
		$updatePath = $UpdatePaths[$updateIndex]
		Assert-AutodeskSignature $updatePath

		# Each update has its own folders, so patches with the same name do not replace each other.
		$updateWorkPath = Join-Path $WorkPath "update-$updateIndex"
		$patchFolder = Join-Path $updateWorkPath 'patches'
		$patchNames = @(Get-ArchiveEntry $updatePath | Where-Object { $_ -match $patchPattern })
		if ($patchNames.Count -gt 0) {
			$null = Invoke-SevenZip (@('e', $updatePath, "-o$patchFolder", '-y') + $patchNames)
			$patchPaths = @($patchNames | ForEach-Object { Join-Path $patchFolder (Split-Path -Leaf $_) })
		}
		else {
			$patchPaths = @(Expand-BurnPatch $updatePath $patchFolder $updateWorkPath)
		}
		if ($patchPaths.Count -eq 0) {
			throw "'$(Split-Path -Leaf $updatePath)' holds no patch that matches '$patchPattern', and is not a Burn bundle with a patch."
		}

		$patchPaths
	}
}

# Applies the patches of the updates to the RTM files of each image in the release media tree, in the sequence of the
# patches. With the .msi of the image, its tables map the cabinet keys to folders. Without it (the RTM files of -Base),
# the keys are matched by file name (ex. _Autodesk.Connectivity.WebServices.dll_<GUID>).
function Install-UpdatePatch([string[]] $UpdatePaths, [string] $MediaTree, [string] $WorkPath) {
	$imageGroups = @($mediaFiles | Where-Object { Test-Path -LiteralPath (Get-TreePath $MediaTree $_) } |
			Group-Object { $image = Get-FileImage $_; "$($image.MediaRoot)|$($image.Msi)" })
	$hasMsi = [bool] (Get-FileImage $imageGroups[0].Group[0]).Msi

	$patchPaths = @(Expand-UpdatePatch $UpdatePaths $hasMsi $WorkPath)
	$allPatches = @(foreach ($patchPath in $patchPaths) {
			Get-PatchInfo $patchPath
		})
	$updateNames = ($UpdatePaths | ForEach-Object { Split-Path -Leaf $_ }) -join ', '
	$appliedPatches = [System.Collections.Generic.List[string]]::new()

	for ($imageIndex = 0; $imageIndex -lt $imageGroups.Count; $imageIndex++) {
		$imageFiles = @($imageGroups[$imageIndex].Group)
		$image = Get-FileImage $imageFiles[0]
		$msiPath = $image.Msi ? (Join-Path $MediaTree $image.Msi) : $null
		$patches = $allPatches

		$productProperties = @{}
		if ($msiPath) {
			foreach ($propertyRow in Get-MsiRows $msiPath "SELECT ``Property``,``Value`` FROM ``Property`` WHERE ``Property``='ProductCode' OR ``Property``='ProductVersion'") {
				$productProperties[$propertyRow[0]] = $propertyRow[1]
			}
			$patches = @($patches | Where-Object ProductCode -EQ $productProperties.ProductCode)
			if ($patches.Count -eq 0) {
				throw "No patch of $updateNames is for product $($productProperties.ProductCode) of $($image.Msi)."
			}
		}

		$productCodes = @($patches.ProductCode | Sort-Object -Unique)
		if ($productCodes.Count -ne 1) {
			throw "The patches of $updateNames are for more than one product: $($productCodes -join ', '). Give the release media, so the import can select the product."
		}

		$wantedPaths = @($imageFiles | ForEach-Object { Get-InstallPath $_ })
		$fileKeys = $null
		if ($msiPath) {
			$fileKeys = Get-FileKeys $msiPath $imageFiles

			# A wanted file without a key would keep its RTM bytes and get the version of the update.
			$filesWithoutKey = @($wantedPaths | Where-Object { -not $fileKeys.ContainsKey($_) })
			if ($filesWithoutKey.Count -gt 0) {
				throw "$(Split-Path -Leaf $msiPath) has no File key for $($filesWithoutKey -join ', ')."
			}
		}

		# All Vault Client DLLs of a release have the same version. Without the .msi, the RTM version is the version of
		# the first package DLL in -Base. The first patch must target it.
		$firstFilePath = Join-Path $MediaTree $image.MediaRoot $wantedPaths[0]
		$currentVersion = $msiPath ? [version] $productProperties.ProductVersion : (Get-FileVersion $firstFilePath)
		$wantedNames = @($imageFiles.Name)

		$sortedPatches = @($patches | Sort-Object Sequence)
		for ($patchIndex = 0; $patchIndex -lt $sortedPatches.Count; $patchIndex++) {
			$patch = $sortedPatches[$patchIndex]
			if (-not (Test-SameBuild $patch.TargetVersion $currentVersion)) {
				throw "$($patch.Name) targets $($patch.TargetVersion). The files of $($image.Msi ?? 'the base') are $currentVersion."
			}

			Write-Host "Apply $($patch.Name) to $($image.Msi ?? 'the base') ($($patch.TargetVersion) to $($patch.UpdatedVersion ?? $patch.TargetVersion))"

			$cabinetFolder = Join-Path $WorkPath "cabinet-$imageIndex-$patchIndex"
			$cabinets = @(Get-ArchiveEntry $patch.Path | Where-Object { $_ -match '^PCW_CAB_[^\\]+$' })
			foreach ($cabinet in $cabinets) {
				$null = Invoke-SevenZip @('e', $patch.Path, "-o$cabinetFolder", '-y', $cabinet)
				$cabinetPath = Join-Path $cabinetFolder $cabinet
				$entryNames = $msiPath ? @($fileKeys.Values) : @(Get-ArchiveEntry $cabinetPath | Where-Object {
						$_ -match '^_(.+)_[0-9A-F]{8}(_[0-9A-F]{4}){3}_[0-9A-F]{12}$' -and $Matches[1] -in $wantedNames
					})
				if ($entryNames.Count -gt 0) {
					$null = Invoke-SevenZip (@('e', $cabinetPath, "-o$cabinetFolder", '-y') + $entryNames)
				}
			}

			foreach ($filePath in $wantedPaths) {
				if ($msiPath) {
					$candidateFiles = @(Join-Path $cabinetFolder $fileKeys[$filePath] | Where-Object { Test-Path -LiteralPath $_ })
				}
				else {
					$keyPattern = '^_' + [regex]::Escape((Split-Path -Leaf $filePath)) + '_[0-9A-F]{8}(_[0-9A-F]{4}){3}_[0-9A-F]{12}$'
					$candidateFiles = @(Get-ChildItem -LiteralPath $cabinetFolder -File -ErrorAction SilentlyContinue |
							Where-Object Name -Match $keyPattern |
							ForEach-Object FullName)
				}

				Update-PatchedFile $candidateFiles (Join-Path $MediaTree $image.MediaRoot $filePath) $filePath $patch.Name
			}

			if ($patch.UpdatedVersion) {
				$currentVersion = $patch.UpdatedVersion
			}
			if (-not $appliedPatches.Contains($patch.Name)) {
				$appliedPatches.Add($patch.Name)
			}
		}

		# An update changes the version of the DLLs. If the first DLL of the image does not have the update (minor)
		# version of the last patch, the patch can have it under a File key that the release media does not have.
		$firstFileVersion = Get-FileVersion $firstFilePath
		if ($firstFileVersion.Major -ne $currentVersion.Major -or $firstFileVersion.Minor -ne $currentVersion.Minor) {
			throw "The patches update $($image.Msi ?? 'the base') to $currentVersion, but $($imageFiles[0].Name) is $firstFileVersion."
		}
	}

	return $appliedPatches.ToArray()
}

# Copies the XML documentation of the Vault SDK into the staging folder, with the names of Packages.json.
function Copy-Documentation([string] $DocumentationFolder, [string] $StagingFolder) {
	foreach ($wantedFile in $wantedFiles | Where-Object Xml) {
		# Some XML files of the Vault SDK have the extension .XML. Windows ignores the case.
		$sourcePath = Join-Path $DocumentationFolder "$($wantedFile.Assembly).xml"
		if (-not (Test-Path -LiteralPath $sourcePath)) {
			Write-Warning "'$DocumentationFolder' has no $($wantedFile.Assembly).xml."
			continue
		}

		[xml] $documentationXml = Get-Content -LiteralPath $sourcePath -Raw
		$documentedAssembly = $documentationXml.doc.assembly.name
		if ($documentedAssembly -ne $wantedFile.Assembly) {
			throw "'$sourcePath' documents '$documentedAssembly', not '$($wantedFile.Assembly)'."
		}

		Copy-Item -LiteralPath $sourcePath -Destination (Join-Path $StagingFolder "$($wantedFile.Assembly).xml")
	}
}

function Get-PackageVersion([string] $StagingFolder) {
	$dllVersions = @(Get-ChildItem -LiteralPath $StagingFolder -Filter '*.dll' | ForEach-Object {
			[pscustomobject]@{ Name = $_.Name; Version = Get-FileVersion $_.FullName }
		})

	$majorVersions = @($dllVersions.Version.Major | Sort-Object -Unique)
	if ($majorVersions.Count -ne 1) {
		throw "The DLLs are from different releases: $(($dllVersions | ForEach-Object { "$($_.Name) $($_.Version)" }) -join ', ')."
	}

	# Software version 25 is Vault 2020, and the minor version is the update (ex. 31.2.115.0 is 2026.2). The file
	# version has no hotfix number, so the patch is 0. Give a hotfix version with -Version.
	$newestVersion = $dllVersions.Version | Sort-Object -Descending | Select-Object -First 1
	$year = $newestVersion.Major + 1995

	return "$year.$($newestVersion.Minor).0"
}

# Check the arguments before a download of several GB.
if (-not $Media -and -not $Update) {
	throw 'Give -Media, -Update, or both.'
}
if ($Base -and ($Media -or -not $Update)) {
	throw 'Give -Base with -Update, and without -Media.'
}
if ($MediaFrameworkFolder -and -not $Media) {
	throw 'Give -MediaFrameworkFolder with -Media. It names folders of the release media.'
}
if ($Base -and -not (Test-Path -LiteralPath $Base -PathType Container)) {
	throw "The base folder '$Base' does not exist."
}
if ($Documentation -and -not (Test-Path -LiteralPath $Documentation -PathType Container)) {
	throw "The documentation folder '$Documentation' does not exist."
}
foreach ($frameworkSource in @($FrameworkFolder | Where-Object { $_ })) {
	if (-not (Test-Path -LiteralPath $frameworkSource -PathType Container)) {
		throw "The framework folder '$frameworkSource' does not exist."
	}
}
if ($Media) {
	$mediaExtension = [System.IO.Path]::GetExtension((Test-Url $Media) ? ([uri] $Media).AbsolutePath : $Media)
	if ($mediaExtension -notin '.7z', '.zip') {
		throw "'$Media' is not a .7z or .zip release media."
	}
}
foreach ($sourceValue in @($Media) + @($Update) | Where-Object { $_ -and (Test-Url $_) }) {
	Assert-AutodeskUri ([uri] $sourceValue)
}

$sevenZip = Get-SevenZip

# .NET and Windows Installer do not use the PowerShell location, so the folders must be full paths.
$WorkFolder = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($WorkFolder)
if ($Documentation) {
	$Documentation = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Documentation)
}
$FrameworkFolder = @($FrameworkFolder | Where-Object { $_ } | ForEach-Object { $PSCmdlet.GetUnresolvedProviderPathFromPSPath($_) })
$workPath = Join-Path $WorkFolder "vault-api-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $workPath

try {
	$mediaTree = Join-Path $workPath 'media'
	$appliedPatches = @()
	$updatePaths = @($Update | Where-Object { $_ } | ForEach-Object { Get-SourceFile $_ $workPath })
	$adixUpdates = @($updatePaths | Where-Object { Test-AdixArchive $_ })
	if ($adixUpdates.Count -gt 0 -and $updatePaths.Count -gt 1) {
		throw "$(Split-Path -Leaf $adixUpdates[0]) holds the complete files. Give only that update."
	}
	$updatePath = $adixUpdates.Count -gt 0 ? $adixUpdates[0] : $null

	if ($updatePath) {
		# An update with .adix packages holds the complete files, so the release media is not necessary.
		if ($Media -or $Base) {
			Write-Host "$(Split-Path -Leaf $updatePath) holds the complete files. The import does not use $($Media ? '-Media' : '-Base')."
		}
		Assert-AutodeskSignature $updatePath
		Expand-AdixPackage $updatePath $mediaTree $workPath
		$appliedPatches = @("$(Split-Path -Leaf $updatePath) (complete files)")
		$releaseFilesSource = 'Update'
	}
	else {
		if ($Base) {
			# Put the RTM files where the files of a release media go. The names come from Packages.json.
			foreach ($wantedFile in $wantedFiles) {
				$baseFile = Join-Path $Base $wantedFile.Name
				if (Test-Path -LiteralPath $baseFile) {
					$targetPath = Get-TreePath $mediaTree $wantedFile
					$null = New-Item -ItemType Directory -Force (Split-Path $targetPath)
					Copy-Item -LiteralPath $baseFile -Destination $targetPath
				}
			}
			$releaseFilesSource = 'Base'
		}
		elseif (-not $Media) {
			throw "$(Split-Path -Leaf $updatePaths[0]) holds Windows Installer patches, which need the release media (-Media) or the RTM files (-Base)."
		}
		else {
			$mediaPath = Get-SourceFile $Media $workPath
			Expand-Media $mediaPath $mediaTree $workPath
			$releaseFilesSource = 'Media'
		}

		if ($updatePaths.Count -gt 0) {
			$appliedPatches = @(Install-UpdatePatch $updatePaths $mediaTree $workPath)
		}
	}

	# The installer files go to a folder of their own first. Their framework gives the name of their final folder.
	$stagingFolder = Join-Path $workPath 'staging'
	$installerFolder = Join-Path $workPath 'installer'
	$null = New-Item -ItemType Directory -Path $stagingFolder, $installerFolder
	foreach ($wantedFile in $wantedFiles) {
		$mediaFilePath = Get-TreePath $mediaTree $wantedFile
		if (-not (Test-Path -LiteralPath $mediaFilePath)) {
			throw "The release media does not contain $($wantedFile.Folder)\$($wantedFile.Name)."
		}
		Copy-Item -LiteralPath $mediaFilePath -Destination (Join-Path $installerFolder $wantedFile.Name)
	}

	Get-ChildItem -LiteralPath $installerFolder -Filter '*.dll' | ForEach-Object { Assert-AutodeskSignature $_.FullName }

	# All Vault Client DLLs of a release have the same version. A DLL with an older version did not get its update.
	$stagedVersions = @(Get-ChildItem -LiteralPath $installerFolder -Filter '*.dll' | ForEach-Object { Get-FileVersion $_.FullName } | Sort-Object -Unique)
	if ($stagedVersions.Count -ne 1) {
		Write-Warning "The DLLs have more than one version: $($stagedVersions -join ', '). Examine the files before the merge."
	}
	$installerVersion = Get-FileVersion (Join-Path $installerFolder $anchorFile.Name)

	$packageVersion = $Version ? $Version : (Get-PackageVersion $installerFolder)
	$releaseYear = $packageVersion.Split('.')[0]
	$frameworks = & (Join-Path $PSScriptRoot 'Get-PackageFramework.ps1') -Manifest $manifest -Version $packageVersion

	$installerFrameworks = @(Get-ChildItem -LiteralPath $installerFolder -Filter '*.dll' | ForEach-Object {
			Resolve-PackageFramework (Get-DllFramework $_.FullName) $frameworks $packageVersion
		} | Sort-Object -Unique)
	if ($installerFrameworks.Count -ne 1) {
		throw "The DLLs of the installer are for more than one framework: $($installerFrameworks -join ', ')."
	}
	Move-Item -LiteralPath $installerFolder -Destination (Join-Path $stagingFolder $installerFrameworks[0])

	foreach ($frameworkSource in $FrameworkFolder) {
		$null = Copy-FrameworkFolder $frameworkSource $frameworks $packageVersion $installerVersion $stagingFolder
	}

	if ($mediaFrameworkFiles.Count -gt 0) {
		# The DLLs of -MediaFrameworkFolder go to a folder of their own, and get the checks of -FrameworkFolder.
		$mediaFrameworkFolderPath = Join-Path $workPath 'media-framework'
		$null = New-Item -ItemType Directory -Path $mediaFrameworkFolderPath
		foreach ($mediaFrameworkFile in $mediaFrameworkFiles) {
			Copy-Item -LiteralPath (Get-TreePath $mediaTree $mediaFrameworkFile) -Destination (Join-Path $mediaFrameworkFolderPath $mediaFrameworkFile.Name)
		}
		$null = Copy-FrameworkFolder $mediaFrameworkFolderPath $frameworks $packageVersion $installerVersion $stagingFolder
	}

	$missingFrameworks = @($frameworks | Where-Object { -not (Test-Path -LiteralPath (Join-Path $stagingFolder $_)) })
	if ($missingFrameworks.Count -gt 0) {
		throw "Vault $packageVersion also needs the $($missingFrameworks -join ', ') DLLs. Give their folder with -FrameworkFolder (ex. the bin\x64\core folder of the Vault SDK of the same update)."
	}

	if ($Documentation) {
		foreach ($framework in $frameworks) {
			Copy-Documentation $Documentation (Join-Path $stagingFolder $framework)
		}
	}

	# Two folders for each release: the RTM (<year>.0.0) and the newest update. An RTM import keeps the update folder,
	# and an update import keeps the RTM folder.
	$targetFolder = Join-Path $contentFolder $packageVersion
	if ((Test-Path -LiteralPath $targetFolder) -and -not $Force) {
		throw "'$targetFolder' exists. Use -Force to replace it."
	}

	$isReleaseVersion = $packageVersion -eq "$releaseYear.0.0"
	$sameReleaseFolders = @(Get-ChildItem -LiteralPath $contentFolder -Directory -ErrorAction SilentlyContinue |
			Where-Object Name -Match "^$releaseYear\.\d+\.\d+$")
	$updateFolders = @($sameReleaseFolders | Where-Object Name -NE "$releaseYear.0.0")
	if (-not $isReleaseVersion) {
		$newerFolders = @($updateFolders | Where-Object { [version] $_.Name -gt [version] $packageVersion })
		if ($newerFolders.Count -gt 0) {
			throw "Source/Content/ holds $($newerFolders.Name -join ', '), which is newer than $packageVersion."
		}
	}

	$replacedFolders = @(
		Get-Item -LiteralPath $targetFolder -ErrorAction SilentlyContinue
		if (-not $isReleaseVersion) {
			$updateFolders | Where-Object Name -NE $packageVersion
		}
	)

	# The installers hold no XML documentation. Without -Documentation, keep the XML files of the folder of this
	# version, or else of the newest other folder of the release, so an import does not remove them. The XML files of
	# the Vault SDK get fewer updates than the DLLs, and the XML files of all frameworks of a release document the same
	# API, so a new framework takes them from another framework folder.
	$olderFolder = @(
		Get-Item -LiteralPath $targetFolder -ErrorAction SilentlyContinue
		$sameReleaseFolders | Where-Object Name -NE $packageVersion | Sort-Object { [version] $_.Name } -Descending
	) | Select-Object -First 1
	if (-not $Documentation -and $olderFolder) {
		foreach ($framework in $frameworks) {
			$olderFrameworkFolders = @(Join-Path $olderFolder.FullName $framework | Where-Object { Test-Path -LiteralPath $_ }) +
				@(Get-ChildItem -LiteralPath $olderFolder.FullName -Directory | Where-Object Name -ne $framework | ForEach-Object FullName)
			foreach ($wantedFile in $wantedFiles | Where-Object Xml) {
				$olderXml = $olderFrameworkFolders | ForEach-Object { Join-Path $_ "$($wantedFile.Assembly).xml" } |
					Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
				if ($olderXml) {
					Copy-Item -LiteralPath $olderXml -Destination (Join-Path $stagingFolder $framework)
				}
			}
		}
	}

	foreach ($replacedFolder in $replacedFolders) {
		Remove-Item -LiteralPath $replacedFolder.FullName -Recurse -Force
	}

	$null = New-Item -ItemType Directory -Path $targetFolder -Force
	Copy-Item -Path (Join-Path $stagingFolder '*') -Destination $targetFolder -Recurse

	# ReleaseFiles tells which input gave the files before the patches: Media, Base, or Update (the complete files of
	# an .adix update).
	[pscustomobject]@{
		Version       = $packageVersion
		Frameworks    = $frameworks -join ', '
		ReleaseFiles  = $releaseFilesSource
		Files         = @(Get-ChildItem -LiteralPath $targetFolder -File -Recurse).Count
		Documentation = @(Get-ChildItem -LiteralPath $targetFolder -Filter '*.xml' -File -Recurse).Count
		Patches       = $appliedPatches -join ', '
		Removed       = @($replacedFolders | Where-Object Name -NE $packageVersion | ForEach-Object Name) -join ', '
	}
}
finally {
	[System.GC]::Collect()
	[System.GC]::WaitForPendingFinalizers()
	Remove-Item -LiteralPath $workPath -Recurse -Force -ErrorAction SilentlyContinue
}
