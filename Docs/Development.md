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
| `Packages.json` | The packages, their dependencies, and the frameworks of each update. Their order is the build order. |
| `Scripts/` | The import and build scripts |
| `Source/` | The pack project |
| `Source/Content/` | The Autodesk files, two folders for each release (the RTM `<year>.0.0` and the newest update), with one folder for each framework |
| `.nuget/` | The icon of the packages |
| `.github/workflows/` | The manual Import and Release workflows, the Build workflow for pull requests, and the weekly Track Updates workflow |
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

The build gives the pack project the frameworks of the version from `Packages.json`. The project targets each of them,
so the package gets a dependency group for each framework. For each framework, it maps the source folder to the
package folder, for the DLL and the XML documentation (when it exists):

```
Source/Content/2025.4.0/net47/<assembly>.dll   ->  ref/net47/<assembly>.dll
Source/Content/2025.4.0/net8.0/<assembly>.dll  ->  ref/net8.0/<assembly>.dll
```

The names are exact. A wildcard (`$(LibraryName).*`) is not correct here: `Autodesk.DataManagement.Client.Framework.*`
also finds the files of `Autodesk.DataManagement.Client.Framework.Vault`.

### Frameworks

`releases` in `Packages.json` gives the frameworks from the first update that uses them:

```json
"2025": { "2025.0": [ "net47", "net8.0" ], "2025.5": [ "net47", "net10.0" ] },
"2026": { "2026.0": [ "net8.0" ], "2026.4": [ "net10.0" ] },
```

A version gets the frameworks of the newest update that is not after it (ex. 2026.3.0 gets `net8.0`).
`Scripts/Get-PackageFramework.ps1` has this rule, and the build and the import use it.

| Release | Frameworks | Why |
| --- | --- | --- |
| 2020 to 2024 | `net47` | The Vault Client is .NET Framework. |
| 2025 | `net47` and `net8.0` (from 2025.5, `net10.0`) | The Vault Client and its extensions are .NET Framework. The Vault add-ins of Inventor, AutoCAD, and Revit 2025 are .NET 8. |
| 2026 | `net8.0` (from 2026.4, `net10.0`) | The Vault Client is .NET. Autodesk does not support .NET Framework for its extensions. |
| 2027 | `net10.0` | As 2026. |

The Vault SDK of 2026 and later also has .NET Framework DLLs, for programs outside the Vault Client (ex. Navisworks).
The packages do not include them, so an extension cannot compile for a framework that the Vault Client does not load.

Sources:

- [Does the Autodesk Vault 2026 SDK support .NET 8 in Vault?](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/Does-the-Vault-2026-SDK-support-NET-8.html)
- [dotnet 10 SDK folders](https://forums.autodesk.com/t5/vault-customization-forum/dotnet-10-sdk-folders/td-p/14203329)
	(an Autodesk engineer gives the .NET version of each update)
- [Autodesk Desktop Products 2025/2026: .NET 10 Updates](https://blog.autodesk.io/autodesk-desktop-products-2025-2026-net-10-updates/)

A .NET change in an update is a breaking change for a consumer with a floating version (ex. `2026.*`): NuGet
selects the newest version first, and then fails if it has no compatible framework. Publish the last update of the
old framework (ex. 2026.3) before you import the first update of the new framework. Autodesk Account gives only the
newest update, so do this when the update comes out. 2026.3 was not imported, so `2026.0.0` is the only `net8.0`
version of 2026.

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
| `.dll` of the second framework of 2025 | The `bin\x64\core` folder of the Vault SDK 2025 (`.NET 8`). The Vault add-ins of the CAD products have the same DLLs, but not `Autodesk.Connectivity.JobProcessor.Extensibility.dll`. |
| `.xml` | The `bin\x64` folder of the Vault SDK (ex. `%ProgramFiles%\Autodesk\Autodesk Vault 2027 SDK\bin\x64`). The Vault Client has no XML documentation. |

The Vault SDK has two sets of DLLs: .NET Framework in `bin\x64`, and .NET in `bin\x64\core`. For 2026 and later, do
not take the DLLs from the Vault SDK: the SDK gets fewer updates than the Vault Client (ex. the SDK 2026 is
`31.1.103.0`, and the Vault Client 2026.2 is `31.2.115.0`). The XML documentation of the SDK describes the same API,
so it is correct with the newer DLLs.

All DLLs of a Vault Client release have the same file version. The major version is the year minus 1995, and the
minor version is the update (ex. `31.2.115.0` is 2026.2). The build number is not a hotfix number, so the import gives
`<year>.<update>.0`. For a hotfix, give the version with `-Version` (ex. `2026.2.1`).

## Add a release or an update

`Source/Content/` keeps two folders for each release: the RTM (`<year>.0.0`) and the newest update. An add-in that
must load in each update builds against the RTM. The import gets the files from the Autodesk
download links, installs nothing, and runs no Autodesk program. [Autodesk Vault installers](Autodesk-Installers.md)
tells where to find the links and how the import uses them.

### Find new updates

The **Track Updates** workflow runs each Sunday (and by hand). It reads the public
[Vault release notes](https://help.autodesk.com/cloudhelp/2027/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_updates_html.html)
of each supported release, and of the next release. For each update or hotfix that is newer than its folder in
`Source/Content/`, it opens an issue (ex. "Update the Vault 2027 packages to 2027.3.0") with the release notes link.
For the next release, it opens an issue when the release has release notes (ex. "Add the Vault 2028 packages"). It
skips an issue that has the same title, also a closed one.

The release notes give no download link, so the workflow imports nothing. Find the link (read
[Find a download link](Autodesk-Installers.md#find-a-download-link)), run the import, and close the issue after the
release. If Autodesk changes the release notes pages, the workflow fails and does not report "up to date": update
`Scripts/Find-VaultUpdate.ps1`.

To check on your computer, without an issue:

```powershell
./Scripts/Find-VaultUpdate.ps1
```

### Run the Import workflow

Select **Actions**, **Import**, and **Run workflow**, and give the URLs of the release:

| Input | Value |
| --- | --- |
| media | The `.7z` of the direct download of the Vault Client, or the `.zip` of the installer media before 2025. Not necessary with an update that holds `.adix` packages. |
| update | The Vault Client update `.exe`. Leave it empty to import the release (RTM) files. |
| base | In place of media: a folder with the RTM files, for a release media that the import cannot read. |
| force | Replaces the folder of this version if it exists. |

The workflow imports the files, builds the packages to check them, and opens a pull request with the URLs and the
file versions. Review it, merge it, and publish with the Release workflow (read [Publishing](Publishing.md)). If the
files are identical to the files in `Source/Content/`, the run opens no pull request and says so in its summary.

The runner has no Vault SDK, so the workflow cannot add XML documentation. It keeps the XML files of the folder of
that version, or else of the newest other folder of the release. For a new release, run the import on your computer with `-Documentation`, or add the XML files after the
import in the same pull request.

### Add a new release (ex. 2028)

1. Add the year and its .NET framework to `releases` in `Packages.json` (ex. `"2028": { "2028.0": [ "net10.0" ] }`).
	Use the framework of the Vault Client DLLs of that release. Merge this change first: the import stops for a year
	that is not in `releases`, and for DLLs of another framework.
	If Autodesk changes the .NET version in an update, add that update the same way (ex. `"2028.4": [ "net12.0" ]`).
2. Run the import on your computer with only `-Media` (the `.7z` of the direct download) and `-Documentation` (the
	`bin\x64` folder of the Vault SDK of that release). Open a pull request that adds `<year>.0.0`.
3. Publish it with the Release workflow. To publish before the first update, you can give a **suffix**
	(ex. `beta.1`).
4. For each update, run the Import workflow with only **update** (or with **media** and **update** for an update
	with Windows Installer patches). Each pull request replaces the older update folder of the release, and keeps the `<year>.0.0` folder. Publish
	each one.

The import supports only the releases that Autodesk supports: the current release and the three before it. When a
new release comes out, the oldest one drops out. Its folder and its packages stay as they are, and it gets no more
imports.

If the import stops for a new release, Autodesk can have changed the installer:

| Error or result | Possible cause | Change |
| --- | --- | --- |
| "The release media must hold one ..." | The Vault Client files moved, or the media holds more than one copy | `folder` in `Packages.json`, or `Find-MediaTree` in the script |
| "No .adix package ... holds ..." | The `.adix` packages use another install folder name | The `VFS\ProgramFilesX64\Autodesk\...Vault...` pattern in `Expand-AdixPackage` |
| A wrong package version | A new version scheme | Run with `-Version`, then fix `Get-PackageVersion` |
| "The DLLs are ... Packages.json gives ..." | Autodesk changed the .NET version in this update | Add the update to `releases` in `Packages.json` |
| "... also needs the ... DLLs" | A version of 2025, without the second framework | Give `-MediaFrameworkFolder` (run the import on your computer) |
| "does not have a valid Autodesk signature" | A new signing certificate | Examine the certificate before you change the check |

### Run the import on your computer

You also need [7-Zip](https://www.7-zip.org/). A source can be a URL or a file that you downloaded:

```powershell
./Scripts/Import-VaultApi.ps1 -Media '<release media .7z URL or path>' -Update '<update .exe URL or path>' -Documentation "$env:ProgramFiles\Autodesk\Autodesk Vault 2026 SDK\bin\x64"
```

For Vault 2025, also give the folders of the media that hold the .NET DLLs (the Vault add-ins of Inventor and Revit).
The patches change them with the other DLLs, so they have the version of the update. The import checks their
signature, version, and framework:

```powershell
./Scripts/Import-VaultApi.ps1 -Media '<release media .7z>' -Update '<update .exe>' -MediaFrameworkFolder 'x64\CC\PD\ADSK\Plgin\INV\Cont','x64\CC\PD\ADSK\Plgin\REVIT\Cont' -Documentation "$env:ProgramFiles\Autodesk\Autodesk Vault 2025 SDK\bin\x64"
```

The Import workflow has no input for `-MediaFrameworkFolder`, so an import of 2025 runs on your computer.
`-FrameworkFolder` gives a folder of DLLs on your computer instead (ex. the `bin\x64\core` folder of the Vault SDK).
Those DLLs must have the version of the Vault Client files.

An update with `.adix` packages needs no release media:

```powershell
./Scripts/Import-VaultApi.ps1 -Update '<update .exe URL or path>'
```

For a release before 2025, `-Media` also accepts the `.zip` file of the installer media of the Vault Client (ex.
`Vault_Professional_Client_2022.zip`), also with `-Update`. Give the Vault Client update `.exe` from the update
`.zip` (ex. `Autodesk_VaultClient_2022.6_Update.exe`), not the `.zip`. For a hotfix, give the version (ex.
`-Version 2023.6.2`):

```powershell
./Scripts/Import-VaultApi.ps1 -Media "$env:USERPROFILE\Downloads\Vault_Professional_Client_2023_RTM.zip" -Update '<folder>\Autodesk_VaultClient_2023.6.2_Update.exe' -Version 2023.6.2
```

A hotfix update can need the update before it (ex. 2021.4.1 needs 2021.4). Give both updates. The import applies
their patches in sequence:

```powershell
./Scripts/Import-VaultApi.ps1 -Media "$env:USERPROFILE\Downloads\Vault_Professional_Client_2021.zip" -Update '<folder>\Autodesk_VaultClient_2021.4_Update.exe', '<folder>\Autodesk_Vault_2021.4.1_Update_(Client).exe' -Version 2021.4.1
```

Read [Tests](Autodesk-Installers.md#tests) for the updates of 2020 to 2024.

An update import removes the older update folder of the same release, keeps the `<year>.0.0` folder, and stops if a
newer update folder exists. An RTM import (only `-Media`) keeps the update folder. Each import stops if the folder of
its version exists (use `-Force` to replace it). For the downloads and the checks, read
[Runner process](Autodesk-Installers.md#runner-process).

### Files from a local installation

The import reads the installer media of 2020 to 2023. The files can also come from a local installation. Put
the DLLs of the `Explorer` folder and the XML files of the SDK `bin\x64` folder in
`Source/Content/<version>/<framework>/` (ex. `Source/Content/2023.0.0/net47/`), with the names of `Packages.json` (the
XML extension in lowercase). Check the Autodesk signature of each DLL first:

```powershell
Get-ChildItem 'Source/Content/2023.0.0' -Filter *.dll -Recurse | Get-AuthenticodeSignature | Format-Table Status, Path
```
