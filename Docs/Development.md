# Development

How to build the packages and add a Vault release or update. To publish them, read
[Publishing](Publishing.md). For the Autodesk download links and installer formats, read
[Autodesk Vault installers](Autodesk-Installers.md).

## Requirements

- Windows.
- [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows).
- The .NET 10 SDK.
- [7-Zip](https://www.7-zip.org/), to run the import. The GitHub Windows runners have it.

## Repository layout

| Path | Contents |
| --- | --- |
| `Packages.json` | The packages, their dependencies, and the framework of each release. Their order is the build order. |
| `Scripts/` | The import and build scripts |
| `Source/` | The pack project |
| `Source/Content/` | The Autodesk files, one folder for each release (the newest update) |
| `.nuget/` | The icon of the packages |
| `.github/workflows/` | The manual Import and Release workflows, and the weekly Track Updates workflow |
| `artifacts/` | The built packages. Not in Git. |

## Build the packages

Build the packages from `Source/Content/<version>/` into `artifacts/packages/`:

```powershell
./Scripts/Build-Packages.ps1
```

To build one version as a prerelease:

```powershell
./Scripts/Build-Packages.ps1 -Version 2027.2.0 -Suffix beta.1
```

The pack project maps the source folder to the package folder with two items, one for the DLL and one for the XML
documentation (when it exists):

```xml
<Content Include="Content\$(ContentVersion)\$(LibraryName).dll" PackagePath="ref\$(TargetFramework)\" />
```

The names are exact. A wildcard (`$(LibraryName).*`) is not correct here: `Autodesk.DataManagement.Client.Framework.*`
also finds the files of `Autodesk.DataManagement.Client.Framework.Vault`.

## Test a package

Add the output folder as a package source in the `nuget.config` of a test project:

```xml
<configuration>
	<packageSources>
		<add key="vault-api" value="<path to this repository>\artifacts\packages" />
	</packageSources>
</configuration>
```

Restore into an isolated package folder (`dotnet build --packages <temporary folder>`). If you use the global
cache and build the same version again, NuGet keeps the old copy: delete
`%USERPROFILE%\.nuget\packages\tylerwarner.vault.api.*` before the next restore.

## Where the files come from

| File | Source |
| --- | --- |
| `.dll` | The `Explorer` folder of the Vault Client (ex. `%ProgramFiles%\Autodesk\Vault Client 2027\Explorer`). These are the assemblies that the Vault Client loads. Each update changes them. |
| `.xml` | The `bin\x64` folder of the Vault SDK (ex. `%ProgramFiles%\Autodesk\Autodesk Vault 2027 SDK\bin\x64`). The Vault Client has no XML documentation. |

Do not take the DLLs from the Vault SDK. In the SDK of 2026 and 2027, the DLLs are .NET Framework (`v4.7` and `v4.8`),
but the Vault Client loads .NET 8 (2026) and .NET 10 (2027) DLLs. The SDK also gets fewer updates than the Vault
Client. The XML documentation of the SDK describes the same API, so it is correct with the newer DLLs.

All DLLs of a Vault Client release have the same file version. The major version is the year minus 1995, and the
minor version is the update (ex. `31.2.115.0` is 2026.2). The build number is not a hotfix number, so the import gives
`<year>.<update>.0`. For a hotfix, give the version with `-Version` (ex. `2026.2.1`).

## Add a release or an update

`Source/Content/` keeps one folder for each release: the newest update. The import gets the files from the Autodesk
download links, installs nothing, and runs no Autodesk program. [Autodesk Vault installers](Autodesk-Installers.md)
tells where to find the links and how the import uses them.

### Find new updates

The **Track Updates** workflow runs each Sunday (and by hand). It reads the public
[Vault release notes](https://help.autodesk.com/cloudhelp/2027/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_release_notes_html.html)
and opens an issue (ex. "Add the Vault 2028 packages") when the release after the newest release in `Source/Content/`
has release notes. It skips an issue that has the same title, also a closed one.

The Vault release notes have no public index of the updates, so the workflow finds new releases only. To find an
update, look at **Product Updates** in Autodesk Account (read
[Find a download link](Autodesk-Installers.md#find-a-download-link)). If Autodesk changes the release notes pages, the
workflow fails and does not report "no new release": update `Scripts/Find-VaultUpdate.ps1`.

To check on your computer, without an issue:

```powershell
./Scripts/Find-VaultUpdate.ps1
```

### Run the Import workflow

Select **Actions**, **Import**, and **Run workflow**, and give the URLs of the release:

| Input | Value |
| --- | --- |
| media | The `.7z` of the direct download of the Vault Client. Not necessary with an update that holds `.adix` packages. |
| update | The Vault Client update `.exe`. Leave it empty to import the release (RTM) files. |
| base | In place of media: a folder with the RTM files, for a release media that the import cannot read. |
| force | Replaces the folder of this version if it exists. |

The workflow imports the files, builds the packages to check them, and opens a pull request with the URLs and the
file versions. Review it, merge it, and publish with the Release workflow (read [Publishing](Publishing.md)). If the
files are identical to the files in `Source/Content/`, the run opens no pull request and says so in its summary.

The runner has no Vault SDK, so the workflow cannot add XML documentation. It keeps the XML files of the folder that
it replaces. For a new release, run the import on your computer with `-Documentation`, or add the XML files after the
import in the same pull request.

### Add a new release (ex. 2028)

1. Add the year and its .NET framework to `releases` in `Packages.json` (ex. `"2028": "net10.0"`). Use the
	framework of the Vault Client DLLs of that release. Merge this change first: the import stops for a year that is
	not in `releases`.
2. Run the import on your computer with only `-Media` (the `.7z` of the direct download) and `-Documentation` (the
	`bin\x64` folder of the Vault SDK of that release). Open a pull request that adds `<year>.0.0`.
3. Publish it with the Release workflow. To publish before the first update, you can give a **suffix**
	(ex. `beta.1`).
4. For each update, run the Import workflow with only **update** (or with **media** and **update** for an update
	with Windows Installer patches). Each pull request replaces the older folder of the release. Publish each one.

The import supports only the releases that Autodesk supports: the current release and the three before it. When a
new release comes out, the oldest one drops out. Its folder and its packages stay as they are, and it gets no more
imports.

If the import stops for a new release, Autodesk can have changed the installer:

| Error or result | Possible cause | Change |
| --- | --- | --- |
| "The release media must hold one ..." | The Vault Client files moved, or the media holds more than one copy | `folder` in `Packages.json`, or `Find-MediaTree` in the script |
| "No .adix package ... holds ..." | The `.adix` packages use another install folder name | The `VFS\ProgramFilesX64\Autodesk\...Vault...` pattern in `Expand-AdixPackage` |
| A wrong package version | A new version scheme | Run with `-Version`, then fix `Get-PackageVersion` |
| "does not have a valid Autodesk signature" | A new signing certificate | Examine the certificate before you change the check |

### Run the import on your computer

You also need [7-Zip](https://www.7-zip.org/). A source can be a URL or a file that you downloaded:

```powershell
./Scripts/Import-VaultApi.ps1 -Media '<release media .7z URL or path>' -Update '<update .exe URL or path>' -Documentation "$env:ProgramFiles\Autodesk\Autodesk Vault 2026 SDK\bin\x64"
```

An update with `.adix` packages needs no release media:

```powershell
./Scripts/Import-VaultApi.ps1 -Update '<update .exe URL or path>'
```

For a release before 2025, `-Media` also accepts a `.zip` file of the installer media, without `-Update`.

The import removes the older folder of the same release, and stops if a newer folder or the same folder exists (use
`-Force` to replace it). For the downloads and the checks, read
[Runner process](Autodesk-Installers.md#runner-process).

### Files from a local installation

The files of 2020 to 2023 can come from installer media and local installations, as the Inventor packages did. Put
the DLLs of the `Explorer` folder and the XML files of the SDK `bin\x64` folder in `Source/Content/<version>/`, with
the names of `Packages.json` (the XML extension in lowercase). Check the Autodesk signature of each DLL first:

```powershell
Get-ChildItem 'Source/Content/2023.0.0' -Filter *.dll | Get-AuthenticodeSignature | Format-Table Status, Path
```
