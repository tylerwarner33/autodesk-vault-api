#Requires -Version 7.0

<#
.SYNOPSIS
	Gives the target frameworks of a package version, from the releases of Packages.json.

.DESCRIPTION
	Each release in Packages.json maps the first update of each set of frameworks to that set
	(ex. "2026": { "2026.0": [ "net8.0" ], "2026.4": [ "net10.0" ] }). A version gets the set of the newest update
	that is not after it (ex. 2026.2.0 gets net8.0, and 2026.4.0 gets net10.0).

	Build-Packages.ps1 and Import-VaultApi.ps1 use this script, so both use the same rule.

.PARAMETER Manifest
	The contents of Packages.json (from ConvertFrom-Json).

.PARAMETER Version
	A package version (ex. 2026.2.0).

.EXAMPLE
	./Scripts/Get-PackageFramework.ps1 -Manifest (Get-Content Packages.json -Raw | ConvertFrom-Json) -Version 2025.4.0
#>
[CmdletBinding()]
[OutputType([string[]])]
param(
	[Parameter(Mandatory)]
	[pscustomobject] $Manifest,

	[Parameter(Mandatory)]
	[ValidatePattern('^\d{4}\.\d+\.\d+$')]
	[string] $Version
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$packageVersion = [version] $Version
$release = "$($packageVersion.Major)"

if ($release -notin $Manifest.releases.PSObject.Properties.Name) {
	throw "Vault $release is not in the releases of Packages.json."
}

$updates = @($Manifest.releases.$release.PSObject.Properties |
		Where-Object { [version] $_.Name -le [version]::new($packageVersion.Major, $packageVersion.Minor) } |
		Sort-Object { [version] $_.Name } -Descending)

if ($updates.Count -eq 0) {
	throw "Packages.json gives no framework for Vault $Version."
}

return [string[]] $updates[0].Value
