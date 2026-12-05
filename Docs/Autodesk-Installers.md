# Autodesk Vault installers

Where to find the Autodesk Vault Client installers and updates, what is inside them, and how a GitHub runner can get
the API files from them. Read [Development](Development.md) for the steps to add a release or an update.

## Status

The import uses the same design as the
[Inventor import](https://github.com/tylerwarner33/autodesk-inventor-api/blob/main/Docs/Autodesk-Installers.md). It
assumes that the Vault Client installers have the same formats as the Inventor installers. No Vault installer has been
examined yet. Replace this section with the results when you examine the first installers.

| Item | Known (from the installed Vault Client and Vault SDK, 2025 to 2027) |
| --- | --- |
| Install folder | `%ProgramFiles%\Autodesk\Vault Client <year>\Explorer` holds the API DLLs. It has no XML documentation. |
| Vault SDK | `%ProgramFiles%\Autodesk\Vault Client <year>\SDK\Setup.exe` installs `%ProgramFiles%\Autodesk\Autodesk Vault <year> SDK`. Its `bin\x64` folder holds the .NET Framework DLLs, and `bin\x64\core` holds the .NET DLLs. Both hold the XML documentation. |
| Framework of the client DLLs | 2025.4: `.NETFramework,Version=v4.7`. 2026.2: `.NETCoreApp,Version=v8.0`. 2027.2: `.NETCoreApp,Version=v10.0`. |
| Framework of the SDK DLLs | `bin\x64`: `v4.7` (2025 and 2026), `v4.8` (2027). `bin\x64\core`: `v8.0` (2025 and 2026), `v10.0` (2027). |
| Other copies | The Vault add-ins of Inventor, AutoCAD, and Revit (`ApplicationPlugins\Vault<product><year>.bundle\Contents`) have the .NET DLLs, also for 2025. They do not have `Autodesk.Connectivity.JobProcessor.Extensibility.dll`. The Office and Outlook add-ins (`DM Apps`) have .NET Framework DLLs, and only 7 of the 10 package DLLs. |
| File versions | All API DLLs of a client release have the same version (2025.4: `30.4.28.0`, 2026.2: `31.2.115.0`, 2027.2: `32.2.162.0`). The .NET Framework and .NET copies of a release also have the same version. |
| Public types | In 2025.4, the `net47` and `net8.0` DLLs have the same public types. The `net8.0` `Autodesk.Connectivity.WebServices.dll` adds one, `System.Web.Services.Protocols.SoapHeader`. |
| Signatures | The DLLs have an Autodesk Authenticode signature. |
| XML file names | Some end in `.XML` (ex. `Autodesk.Connectivity.WebServices.XML`). The import writes `.xml`. |

| Item | Assumed (check with the first installers) |
| --- | --- |
| Download host | Public Autodesk CDN links (`efulfillment.autodesk.com`, `up1.autodesk.com`). |
| Release (RTM) media, 2025 and 2026 | An extractor `.exe` and a `.7z` archive, with an administrative image of the Vault Client and its `.msi`. |
| Update, 2025 and 2026 | An ODIS `.exe` with a `.7z` archive inside, which holds Windows Installer patches (`.msp`). |
| 2027 and later | `.adix` packages (ZIP files with complete files). An update needs no release media. |
| .NET DLLs of 2025 | Not in the Vault Client files that the import reads. The import gets them with `-FrameworkFolder`. If the release media holds the Vault SDK or the CAD add-ins with all 10 DLLs, the import can read them from it in a later change. |

The import does not need the folder and package names of the installer. It finds the Vault Client files by the path
of the first package of `Packages.json` (`...\Explorer\Autodesk.Connectivity.Extensibility.Framework.dll`):

- In a `.7z` release media, the folder before the install folder (ex. `x64\<package>`) must hold the `.msi`.
- In an `.adix` package, the files must be under `VFS\ProgramFilesX64\Autodesk\<folder with "Vault">\Explorer\`. The
	import reads the packages with "Client" in the name first.

## Find a new release

Each release has public release notes. The page of a release that Autodesk has not released gives 404:

```
https://help.autodesk.com/cloudhelp/<year>/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_release_notes_html.html
```

On 2026-12-03, the pages of 2025, 2026, and 2027 gave 200, and the page of 2028 gave 404. The release notes have no
public index of the updates (`Vault-ReleaseNotes-CLC/files/release_notes/` has the fixed issues of the release only).
The weekly Track Updates workflow reads these pages. Read [Find new updates](Development.md#find-new-updates).

## Find a download link

### Autodesk Account

1. Sign in at [manage.autodesk.com](https://manage.autodesk.com).
2. For an update, go to **Products and Services**, **Product Updates**, or open the product and select the
	**Updates** tab. Set the release date filter to **All** if you do not find the update.
3. For the release media, open the product, select the arrow next to **Install**, and select **Direct download**.
4. To get the URL and not the file, use **Copy Download Link**.

Autodesk Account gives only the newest update of each release, and sometimes one update before it. When a newer
update replaces an update, Autodesk removes the older one, also with the release date filter set to **All**. Import
and publish each update while Autodesk Account gives it. A version that you do not publish then cannot be added
later. This is the result for Inventor Professional on 2026-12-04, which gave 6 of the updates of 2024 to 2027
([Inventor installers](https://github.com/tylerwarner33/autodesk-inventor-api/blob/main/Docs/Autodesk-Installers.md#autodesk-account)).

Autodesk documentation:

- [How to get a direct download link rather than web install file](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/How-to-get-a-direct-download-link-rather-than-web-install-file-for-Autodesk-software.html)
- [How to download product updates from Autodesk Account](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/How-to-Access-Product-Updates-in-Autodesk-Accounts.html)
- [Understanding the download methods in Autodesk Account](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/Understanding-the-download-methods-in-Autodesk-Account.html)
- [Vault Build Numbers](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/Vault-Build-Numbers.html)

You must sign in to find a link. A runner does not sign in to download the file.

A link that you copy from Autodesk Account can have a `?session_id=…` query. Remove it: the value belongs to your
download session.

### Autodesk Community

The Installation & Licensing forum has a thread of direct links for each product year (ex.
[2026 Product Download links](https://forums.autodesk.com/t5/installation-licensing-forum/2026-product-download-links/m-p/13389658)).
The links in them point to Autodesk hosts. Check each link against Autodesk Account before you use it.

### Do not use other hosts

Third-party sites copy these links and also host modified installers. Use only a URL on an Autodesk host, and check
the Autodesk signature of each file.

## Runner process

[`Scripts/Import-VaultApi.ps1`](../Scripts/Import-VaultApi.ps1) does these steps, and the
[Import workflow](../.github/workflows/Import.yml) runs it on a GitHub runner. It uses public URLs only, and installs
nothing.

If the update `.exe` holds `.adix` packages, the import downloads only the update, checks its signature, and extracts
the API files from the package that holds them. With no update, it takes them from the `.adix` of the release media.
Then it continues at step 5.

1. **Get the RTM files of the year.** Download the release media `.7z`, find the Vault Client files in its listing,
	and extract only the `.msi` and the API files. The import downloads the archive on each run, so the repository
	keeps no more Autodesk files. The import follows each redirect itself and checks its host too. A connection that
	sends no data for 2 minutes stops the download.
2. **Get the patches.** Check the Autodesk signature of the update `.exe`, and extract each `<name>.<version>.msp`
	from the folder of the `.msi`.
3. **Check the patch targets.** `ExtractPatchXMLData` of Windows Installer gives the target product, the target
	version, the updated version, and the sequence of each patch. The import uses only the patches for the product of
	the `.msi`. Each patch must target the RTM version or the result of the patch before it (in the order of the
	sequence). Stop if not.
4. **Rebuild the files.** Extract the cabinet of each patch. For each API file, take the complete file if the cabinet
	has one, or apply the `PA19` delta to the current file with `ApplyPatchToFileW`. A file that the cabinet does not
	hold did not change. Each API file in the media must have a `File` key. Stop if not.
5. **Check the result.** Each `.dll` must have a valid Autodesk signature. After the patches, the first package DLL
	must have the major and minor version of the last patch. A warning tells when the DLLs do not all have the same
	version.
6. **Find the frameworks.** `Packages.json` gives the frameworks of the version. The target framework of the DLLs
	must be one of them. For a version with two frameworks (2025), `-FrameworkFolder` gives the DLLs of the other one,
	with the same checks and the same update version. Stop if a framework has no DLLs.
7. **Add the XML documentation** from `-Documentation` to each framework, or keep the XML files of the folder of
	that version, or else of the newest other folder of the release. Each XML file must document the assembly of its
	name.
8. **Write `Source/Content/<version>/<framework>/`.** An update import removes the older update folder of that year,
	and keeps the RTM folder (`<year>.0.0`). If the folder of that version exists, stop, unless the `force` input
	(`-Force`) is on. The workflow then builds the packages and opens a pull
	request with the URLs. Publish only after the merge, with the Release workflow.

## Tests

No test with a Vault installer yet. Record each test here (the sources, the result, and a comparison with the files
of a local installation), as the Inventor import did.
