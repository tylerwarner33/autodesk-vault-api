#Requires -Version 7.0

<#
.SYNOPSIS
	Finds the Vault updates and releases that Autodesk published after the files in Source/Content/.

.DESCRIPTION
	Reads the public Vault release notes on help.autodesk.com. Each release has an index of its updates, with one page
	for each update (ex. updates/Vault_ReleaseNotes_CLC_updates_fixed_defects_2024_5_2_html.html is 2024.5.2). The
	script compares the newest update of each tracked release with its folder in Source/Content/.

	The tracked releases are the releases that Autodesk supports: the newest release in Source/Content/ and the three
	before it. The script also looks for the next release, which has no folder yet.

	The release notes give no download link. To import an update, find its link (Docs/Autodesk-Installers.md) and run
	the import (Docs/Development.md).

	The script downloads no Autodesk installer, and changes no file. With -CreateIssue, it opens one GitHub issue for
	each new update or release (with the GitHub CLI), and skips an issue that has the same title.

	If a release notes page that must exist cannot be read, or has update links that the script cannot read, the script
	stops. Autodesk can change the page names, and a wrong "up to date" result would hide the updates.

.PARAMETER ContentFolder
	The folder with one subfolder for each version. The default is Source/Content/.

.PARAMETER CreateIssue
	Opens a GitHub issue for each new update or release. Without it, the script only returns the results.

.EXAMPLE
	./Scripts/Find-VaultUpdate.ps1

.EXAMPLE
	./Scripts/Find-VaultUpdate.ps1 -CreateIssue
#>
[CmdletBinding()]
param(
	[string] $ContentFolder,

	[switch] $CreateIssue
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
if (-not $ContentFolder) {
	$ContentFolder = Join-Path $repositoryRoot 'Source' 'Content'
}

# Autodesk supports the current release and the three before it.
$supportedReleaseCount = 4
$releaseNotesRoot = 'https://help.autodesk.com/cloudhelp/{0}/ENU/Vault-ReleaseNotes-CLC/files/'
$updateIndexName = 'Vault_ReleaseNotes_CLC_updates_html.html'
$releaseNotesName = 'Vault_ReleaseNotes_CLC_release_notes_html.html'
$repositoryUrl = 'https://github.com/tylerwarner33/autodesk-vault-api'
$manifest = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Packages.json') -Raw | ConvertFrom-Json
$packageFrameworkScript = Join-Path $PSScriptRoot 'Get-PackageFramework.ps1'

# Returns the page text, or $null if the page does not exist.
function Get-ReleaseNotesPage([string] $PageUrl) {
	$response = Invoke-WebRequest -Uri $PageUrl -SkipHttpErrorCheck -MaximumRetryCount 3 -RetryIntervalSec 10
	if ($response.StatusCode -eq 404) {
		return $null
	}
	if ($response.StatusCode -ne 200) {
		throw "'$PageUrl' gives HTTP $($response.StatusCode)."
	}

	return [string] $response.Content
}

# The newest update in the update index of a release, or $null if the index does not exist or lists no update.
function Get-NewestUpdate([int] $ReleaseYear) {
	$indexUrl = ($releaseNotesRoot -f $ReleaseYear) + $updateIndexName
	$indexPage = Get-ReleaseNotesPage $indexUrl
	if ($null -eq $indexPage) {
		return $null
	}

	# Ex. updates/Vault_ReleaseNotes_CLC_updates_fixed_defects_2024_5_2_html.html is 2024.5.2. 2024_0_1 is 2024.0.1, and
	# 2024_5 is 2024.5.0. Each update link of the year must have this format, or a new update could stay hidden. So the
	# first pattern accepts each path and both types of quotes, and the second one checks the format.
	$linkPattern = "^updates/Vault_ReleaseNotes_CLC_updates_fixed_defects_$($ReleaseYear)_(?<release>\d+(?:_\d+)?)_html\.html$"
	$updates = foreach ($hrefMatch in [regex]::Matches($indexPage, "href\s*=\s*[`"'](?<link>[^`"']*_updates_[^`"']*_$($ReleaseYear)_[^`"']*)[`"']")) {
		$link = $hrefMatch.Groups['link'].Value
		$linkMatch = [regex]::Match($link, $linkPattern)
		if (-not $linkMatch.Success) {
			throw "The update link '$link' has an unknown format. Autodesk can have changed the release notes. Read $indexUrl."
		}

		$releaseParts = @($linkMatch.Groups['release'].Value.Split('_') | ForEach-Object { [int] $_ })
		$updatePatch = $releaseParts.Count -gt 1 ? $releaseParts[1] : 0
		[pscustomobject]@{
			Version         = [version]::new($ReleaseYear, $releaseParts[0], $updatePatch)
			ReleaseNotesUrl = ($releaseNotesRoot -f $ReleaseYear) + $link
		}
	}

	return $updates | Sort-Object Version -Descending | Select-Object -First 1
}

function New-IssueBody([pscustomobject] $Result) {
	$isNewRelease = -not $Result.PackagedVersion
	$summary = $isNewRelease `
		? "Autodesk released Vault $($Result.ReleaseYear). Source/Content/ has no folder for it yet." `
		: "Autodesk released the Vault $($Result.NewVersion) update."
	$currentVersion = $isNewRelease ? '' : "- Current version: $($Result.PackagedVersion)`n"
	$packagesStep = $isNewRelease `
		? 'Add the year and its frameworks to `releases` in `Packages.json`, and merge this change first.' `
		: 'If the update changes the .NET version, add the update to `releases` in `Packages.json`, and merge this change first.'

	# The Import workflow has no input for the version of a hotfix (its file versions do not give its number), and none
	# for the folders of a second framework.
	$importNotes = @(
		if (([version] $Result.NewVersion).Build -gt 0) {
			"This is a hotfix: give ``-Version $($Result.NewVersion)``. It can need the update before it."
		}
		if (-not $isNewRelease -and @(& $packageFrameworkScript -Manifest $manifest -Version $Result.NewVersion).Count -gt 1) {
			"Vault $($Result.ReleaseYear) has more than one framework: give ``-MediaFrameworkFolder``."
		}
	)
	$importNote = $importNotes.Count -gt 0 ? "`n   Run the import on your computer, not with the Import workflow. $($importNotes -join ' ')" : ''
	$importSection = $isNewRelease ? 'add-a-new-release-ex-2028' `
		: $importNotes.Count -gt 0 ? 'run-the-import-on-your-computer' `
		: 'run-the-import-workflow'

	@"
$summary

$currentVersion- New version: $($Result.NewVersion)
- [Release notes]($($Result.ReleaseNotesUrl))

To add it:

1. $packagesStep
2. Find the download links in [Autodesk Vault installers]($repositoryUrl/blob/main/Docs/Autodesk-Installers.md#find-a-download-link).
3. Import the files as [Development]($repositoryUrl/blob/main/Docs/Development.md#$importSection) tells.$importNote
4. Review and merge the pull request of the import, then publish with the Release workflow.

This issue comes from the Track Updates workflow.
"@
}

# The newest folder of each release.
$packagedVersions = @(Get-ChildItem -LiteralPath $ContentFolder -Directory |
		Where-Object Name -Match '^\d{4}\.\d+\.\d+$' |
		ForEach-Object { [version] $_.Name } |
		Group-Object Major |
		ForEach-Object { $_.Group | Sort-Object -Descending | Select-Object -First 1 })
if ($packagedVersions.Count -eq 0) {
	throw "'$ContentFolder' holds no release folder."
}

$newestReleaseYear = ($packagedVersions | Measure-Object Major -Maximum).Maximum
$trackedVersions = @($packagedVersions | Where-Object Major -gt ($newestReleaseYear - $supportedReleaseCount) | Sort-Object Major)

# The release notes of a release in Source/Content/ must exist. If not, "Vault <next year> is not released" can be wrong.
$newestReleaseNotesUrl = ($releaseNotesRoot -f $newestReleaseYear) + $releaseNotesName
if ($null -eq (Get-ReleaseNotesPage $newestReleaseNotesUrl)) {
	throw "The release notes of Vault $newestReleaseYear give 404, but Source/Content/ holds it. Autodesk can have changed the release notes. Read $newestReleaseNotesUrl."
}

$results = @(
	foreach ($packagedVersion in $trackedVersions) {
		$releaseYear = $packagedVersion.Major
		$newestUpdate = Get-NewestUpdate $releaseYear

		if ($null -eq $newestUpdate) {
			# A release without an update can have no update index yet. After its first update, the index must exist.
			if ($packagedVersion -gt [version]::new($releaseYear, 0, 0)) {
				throw "The update index of Vault $releaseYear has no update, but Source/Content/ holds $packagedVersion. Autodesk can have changed the release notes. Read $(($releaseNotesRoot -f $releaseYear) + $updateIndexName)."
			}
			Write-Host "Vault $releaseYear has no update yet ($packagedVersion)."
			continue
		}

		if ($newestUpdate.Version -lt $packagedVersion) {
			throw "Source/Content/ holds $packagedVersion, which is newer than the newest update $($newestUpdate.Version) in the release notes. Autodesk can have changed the release notes."
		}
		if ($newestUpdate.Version -eq $packagedVersion) {
			Write-Host "Vault $releaseYear is up to date ($packagedVersion)."
			continue
		}

		[pscustomobject]@{
			ReleaseYear     = $releaseYear
			PackagedVersion = $packagedVersion.ToString()
			NewVersion      = $newestUpdate.Version.ToString()
			ReleaseNotesUrl = $newestUpdate.ReleaseNotesUrl
			Title           = "Update the Vault $releaseYear packages to $($newestUpdate.Version)"
		}
	}

	# The next release. Its first import is the RTM, also when it has an update.
	$nextReleaseYear = $newestReleaseYear + 1
	$nextReleaseNotesUrl = ($releaseNotesRoot -f $nextReleaseYear) + $releaseNotesName
	if ($null -eq (Get-ReleaseNotesPage $nextReleaseNotesUrl)) {
		Write-Host "Vault $nextReleaseYear is not released yet."
	}
	else {
		[pscustomobject]@{
			ReleaseYear     = $nextReleaseYear
			PackagedVersion = $null
			NewVersion      = "$nextReleaseYear.0.0"
			ReleaseNotesUrl = $nextReleaseNotesUrl
			Title           = "Add the Vault $nextReleaseYear packages"
		}
	}
)

if ($CreateIssue) {
	$existingTitles = @(gh issue list --state all --limit 1000 --json title --jq '.[].title')
	if ($LASTEXITCODE -ne 0) {
		throw 'The GitHub CLI could not read the issues.'
	}

	foreach ($result in $results) {
		if ($result.Title -in $existingTitles) {
			Write-Host "An issue exists: $($result.Title)"
			continue
		}

		gh issue create --title $result.Title --body (New-IssueBody $result)
		if ($LASTEXITCODE -ne 0) {
			throw "The issue '$($result.Title)' could not be created."
		}
	}
}

$results
