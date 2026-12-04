#Requires -Version 7.0

<#
.SYNOPSIS
	Finds the Vault release that Autodesk published after the files in Source/Content/.

.DESCRIPTION
	Reads the public Vault release notes on help.autodesk.com. Each release has a release notes page:

	https://help.autodesk.com/cloudhelp/<year>/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_release_notes_html.html

	The page of a release that Autodesk has not released gives 404. The script looks for the page of the release after
	the newest release in Source/Content/.

	The Vault release notes have no public index of the updates (the Inventor release notes have one), so the script
	does not find updates. Read Docs/Development.md.

	The script downloads no Autodesk installer, and changes no file. With -CreateIssue, it opens a GitHub issue for a
	new release (with the GitHub CLI), and skips an issue that has the same title.

	The release notes page of the newest release in Source/Content/ must exist. If it does not, the script stops:
	Autodesk can have changed the page names, and a wrong "up to date" result would hide a new release.

.PARAMETER ContentFolder
	The folder with one subfolder for each release. The default is Source/Content/.

.PARAMETER CreateIssue
	Opens a GitHub issue for a new release. Without it, the script only returns the result.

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

$releaseNotesUrl = 'https://help.autodesk.com/cloudhelp/{0}/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_release_notes_html.html'
$repositoryUrl = 'https://github.com/tylerwarner33/autodesk-vault-api'

# True if the page exists, false if it gives 404.
function Test-ReleaseNotesPage([string] $PageUrl) {
	$response = Invoke-WebRequest -Uri $PageUrl -SkipHttpErrorCheck -MaximumRetryCount 3 -RetryIntervalSec 10
	if ($response.StatusCode -eq 404) {
		return $false
	}
	if ($response.StatusCode -ne 200) {
		throw "'$PageUrl' gives HTTP $($response.StatusCode)."
	}

	return $true
}

function New-ReleaseIssueBody([pscustomobject] $Result) {
	@"
Autodesk released Vault $($Result.ReleaseYear). Source/Content/ has no folder for it yet.

- New version: $($Result.NewVersion)
- [Release notes]($($Result.ReleaseNotesUrl))

To add it:

1. Add the year and its frameworks to ``releases`` in ``Packages.json``, and merge this change first.
2. Find the download links in [Autodesk Vault installers]($repositoryUrl/blob/main/Docs/Autodesk-Installers.md).
3. Run the Import workflow with the inputs in [Development]($repositoryUrl/blob/main/Docs/Development.md#run-the-import-workflow).
4. Review and merge the pull request of the import, then publish with the Release workflow.

This issue comes from the Track Updates workflow.
"@
}

$releaseYears = @(Get-ChildItem -LiteralPath $ContentFolder -Directory -ErrorAction SilentlyContinue |
		Where-Object Name -Match '^\d{4}\.\d+\.\d+$' |
		ForEach-Object { ([version] $_.Name).Major } |
		Sort-Object -Unique)
if ($releaseYears.Count -eq 0) {
	Write-Host "'$ContentFolder' holds no release folder. Nothing to compare."
	return
}

$newestReleaseYear = $releaseYears[-1]
$newestReleaseNotesUrl = $releaseNotesUrl -f $newestReleaseYear
if (-not (Test-ReleaseNotesPage $newestReleaseNotesUrl)) {
	throw "The release notes of Vault $newestReleaseYear give 404, but Source/Content/ holds it. Autodesk can have changed the release notes. Read $newestReleaseNotesUrl."
}

$results = @(
	$nextReleaseYear = $newestReleaseYear + 1
	$nextReleaseNotesUrl = $releaseNotesUrl -f $nextReleaseYear
	if (Test-ReleaseNotesPage $nextReleaseNotesUrl) {
		[pscustomobject]@{
			ReleaseYear     = $nextReleaseYear
			NewVersion      = "$nextReleaseYear.0.0"
			ReleaseNotesUrl = $nextReleaseNotesUrl
			Title           = "Add the Vault $nextReleaseYear packages"
		}
	}
	else {
		Write-Host "Vault $nextReleaseYear is not released yet."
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

		gh issue create --title $result.Title --body (New-ReleaseIssueBody $result)
		if ($LASTEXITCODE -ne 0) {
			throw "The issue '$($result.Title)' could not be created."
		}
	}
}

$results
