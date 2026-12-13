# Autodesk Vault installers

Where to find the Autodesk Vault Client installers and updates, what is inside them, and how a GitHub runner can get
the API files from them. Read [Development](Development.md) for the steps to add a release or an update.

## Status

The import uses the same design as the
[Inventor import](https://github.com/tylerwarner33/autodesk-inventor-api/blob/main/Docs/Autodesk-Installers.md). It
assumed that the Vault Client installers have the same formats as the Inventor installers. The installers of 2020 to
2027 were examined on 2026-12-05 (read [Tests](#tests)).

| Item | Examined (installer media and updates, 2020 to 2024) |
| --- | --- |
| Release (RTM) media | A `.zip` of the installer media (ex. `Vault_Professional_Client_2022.zip`). The 2020 and 2021 files have a top folder with the name of the `.zip`. |
| Administrative image | The `.msi` of the Vault Client is `x64\VP\VaultPro.msi` (2020) or `x64\CC\ClientCore.msi` (2021 to 2023). The API DLLs are in `PF\ADSK\VP\Exp\` (2020) or `PF\ADSK\Vault\Exp\` (2021 to 2023) below it. `Exp` is the source name of the `Explorer` folder in the `Directory` table. |
| Two images (2024) | In 2024, `x64\CC\ClientCore.msi` has 8 API DLLs in `PF\ADSK\Vault\Exp\`, and `x64\VP\VaultPro.msi` has `Autodesk.Connectivity.Explorer.Extensibility.dll` and `Autodesk.Connectivity.Explorer.ExtensibilityTools.dll` in `PF\ADSK\VP\Exp\`. Both install to the same `Explorer` folder. Each patch targets both products. |
| Other copies in the media | The CAD add-ins (`PD\ADSK\Plgin\...`, or `Addin\...` in 2020 and 2021) and the Office and Outlook add-ins (`DM\...`) have some of the API DLLs. Only `Exp` has all 10 (in 2024, the two `Exp` folders together). |
| Update, 2022 to 2024 | A `.zip` with an update `.exe` for the client, the server, and the file server. The client `.exe` is an ODIS bundle that 7-Zip opens. It holds the patches in `x64\Client\` (ex. `VaultClient.2023.6.msp` and `VaultClient.2023.6.2.msp`), and a language pack patch for each language. The 2024.5.2 update also holds `x64\dwgviewr\dwgviewr.adix`, so an `.adix` in an archive with `.msi` or `.msp` files does not mean complete files. |
| Update, 2020 and 2021 | The client `.exe` is a WiX Burn bundle. 7-Zip opens only the cabinet of the setup program, which holds the Burn manifest as entry `0`. The patch (ex. `Autodesk Vault 2020.3.8 Update (Client).msp`) is payload `a0` in the attached container, a cabinet at the end of the `.exe`. 7-Zip finds it with the type `-t#`. The manifest gives the SHA-1 hash of each payload. |
| Patch targets | One client patch targets the client product of each Vault edition (ex. 4 product codes in `VaultClient.2022.6.msp`). The product code of the `.msi` selects the target. |
| Hotfix updates | A hotfix can need the update before it. `2023.6.2` holds `2023.6` and `2023.6.2`, and `2024.5.2` holds `2024.5` and `2024.5.2`. `2020.3.8` targets `2020.3` (`25.3.22.0`), and `2021.4.1` targets `2021.4` (`26.4.7.0`), but they do not hold that update. Give both updates to `-Update`. |
| Hotfix file versions | A hotfix changes only some DLLs. After `2023.6.2`, 3 DLLs are `28.6.15.20`, and 7 stay `28.6.15.0`. The file version gives no hotfix number, so give `-Version`. |
| Framework | The DLLs of 2020 to 2024 are `.NETFramework,Version=v4.7` or older (the `net47` folder). |
| Vault SDK | The media holds `...\SDK\Setup.exe` of the Vault SDK (`x64\VP\PF\ADSK\VP\SDK\` in 2020, `x64\CC\PF\ADSK\Vault\SDK\` from 2021). It has an Autodesk signature. It is a Delphi setup program that 7-Zip cannot open, so the import cannot get the XML documentation from the media. Extract only `Setup.exe` from the media, and run it to install the SDK without the Vault Client, to `%ProgramFiles%\Autodesk\Autodesk Vault <year> SDK`. Its `bin\x64` folder has 9 XML files: one for each package, but not `Autodesk.Connectivity.WebServices.WCF`. Give it to `-Documentation`. |
| Vault Server media | `VP_Server_2024.zip` is the Vault Server media. It holds no Vault Client files. Use `VP_Client_2024.zip`. |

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

| Item | Examined (installer media and updates, 2025 to 2027) |
| --- | --- |
| Download host | `efulfillment.autodesk.com`. Autodesk Account gives a link with a `session_id` query. The file has the same URL without it. |
| Release (RTM) media | A `.7z` of the installer media (ex. `VPC2026_ENU_64bit_DB_002_002.7z`), about 4 GB. It has the same two images as 2024: `x64\CC\ClientCore.msi` (8 DLLs) and `x64\VP\VaultPro.msi` (2 DLLs). |
| Update | An ODIS `.exe` (ex. `Autodesk_VaultClient_2026.4_Update.exe`) with `x64\Client\VaultClient.<version>.msp`, as in 2022 to 2024. 2027 also uses `.msp` patches, not `.adix` packages. |
| .NET DLLs of 2025 | The Vault add-ins in the media hold them: `x64\CC\PD\ADSK\Plgin\INV\Cont\` has 9 (not `Autodesk.Connectivity.JobProcessor.Extensibility.dll`), and `x64\CC\PD\ADSK\Plgin\REVIT\Cont\` has 8 (with it). Both are in `ClientCore.msi`, so the patch also changes them: the RTM DLLs are `net8.0`, and the `2025.5` DLLs are `net10.0`. Give both folders to `-MediaFrameworkFolder`. The import takes each DLL from the first folder that holds it. |
| Framework | `2025.0`: `net47` and `net8.0`. `2025.5`: `net47` and `net10.0`. `2026.0`: `net8.0`. `2026.4`: `net10.0`. `2027.0` and `2027.2`: `net10.0`. |
| Vault SDK | The installed SDK of 2025 is the `2025.4` SDK (`30.4.28.0`), of 2026 `31.1.103.0`, and of 2027 `32.0.71.0`. The import uses the XML files of `bin\x64` for each framework. |
| Interface change | 2026 adds `IExplorerExtension.DockPanels()`. An extension for 2025 that implements `IExplorerExtension` does not compile against 2026 without it. |
| Older updates | Autodesk Account gives only the newest update. `2026.3`, the last `net8.0` update of 2026, is not available. |

The import does not need the folder and package names of the installer:

- In a `.7z` or `.zip` release media, it finds the one folder that holds all package DLLs of `Packages.json` (ex.
	`x64\CC\PF\ADSK\Vault\Exp`). The nearest folder above it with one `.msi` is the folder of the `.msi` (ex. `x64\CC`).
- In an `.adix` package, the files must be under `VFS\ProgramFilesX64\Autodesk\<folder with "Vault">\Explorer\`. The
	import reads the packages with "Client" in the name first.

## Find a new update

Each release has a public index of its updates in the release notes, with one page for each update and hotfix:

```
https://help.autodesk.com/cloudhelp/<year>/ENU/Vault-ReleaseNotes-CLC/files/Vault_ReleaseNotes_CLC_updates_html.html
```

The page name gives the version (ex. `updates/Vault_ReleaseNotes_CLC_updates_fixed_defects_2024_5_2_html.html` is
2024.5.2). Unlike the Inventor page names, it does not give the month. The release notes page of a release
(`Vault_ReleaseNotes_CLC_release_notes_html.html`) gives 404 until Autodesk releases it. On 2026-12-13, both pages of
2024 to 2027 gave 200, and both pages of 2028 gave 404.

The weekly Track Updates workflow reads these pages and opens an issue for each new update. Read
[Find new updates](Development.md#find-new-updates). The pages give no download link, so find the link as the next
section tells.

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

1. **Get the RTM files of the year.** Download the release media `.7z` (or `.zip` before 2025), find the Vault
	Client files in its listing, and extract only the `.msi` and the API files. The import downloads the archive on
	each run, so the repository keeps no more Autodesk files. The import follows each redirect itself and checks its
	host too. A connection that sends no data for 2 minutes stops the download.
2. **Get the patches.** Check the Autodesk signature of the update `.exe`, and extract each `.msp`. For a WiX Burn
	bundle (2020 and 2021), extract each `.msp` payload of the Burn manifest from the attached container, and compare
	its SHA-1 hash with the manifest.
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
	must be one of them. For a version with two frameworks (2025), `-MediaFrameworkFolder` gives the folders of the
	media that hold the DLLs of the other one. The patches change them with the other DLLs. `-FrameworkFolder` gives a
	folder on the computer instead. Both get the same checks and must have the same update version. Stop if a framework
	has no DLLs.
7. **Add the XML documentation** from `-Documentation` to each framework, or keep the XML files of the folder of
	that version, or else of the newest other folder of the release. Each XML file must document the assembly of its
	name.
8. **Write `Source/Content/<version>/<framework>/`.** An update import removes the older update folder of that year,
	and keeps the RTM folder (`<year>.0.0`). If the folder of that version exists, stop, unless the `force` input
	(`-Force`) is on. The workflow then builds the packages and opens a pull
	request with the URLs. Publish only after the merge, with the Release workflow.

## Tests

Record each test here (the sources and the result), as the Inventor import did.

On 2026-12-05, with installer files from Autodesk Account, on a local computer:

| Sources | Result | Notes |
| --- | --- | --- |
| `Vault_Professional_Client_2020.zip` | `2020.0.0`, `25.0.66.0` | |
| `Vault_Professional_Client_2020.zip` + `Autodesk_Vault_2020.3_Update_(Client).exe` + `Autodesk_VaultClient_2020.3.8_Update.exe` | `2020.3.8` (`-Version`), `25.3.22.0` and `25.3.22.80` | 2 Burn bundles, 2 patches applied, in sequence. 3 DLLs changed in the hotfix. |
| `Vault_Professional_Client_2021.zip` | `2021.0.0`, `26.0.63.0` | |
| `Vault_Professional_Client_2021.zip` + `Autodesk_VaultClient_2021.4_Update.exe` + `Autodesk_Vault_2021.4.1_Update_(Client).exe` | `2021.4.1` (`-Version`), `26.4.7.0` and `26.4.7.10` | 2 Burn bundles, 2 patches applied, in sequence. 3 DLLs changed in the hotfix. |
| `Vault_Professional_Client_2022.zip` | `2022.0.0`, `27.0.80.0` | |
| `Vault_Professional_Client_2022.zip` + `Autodesk_VaultClient_2022.6_Update.exe` | `2022.6.0`, `27.6.24.0` | 1 patch applied. All 10 DLLs changed. |
| `Vault_Professional_Client_2023_RTM.zip` | `2023.0.0`, `28.0.83.0` | |
| `Vault_Professional_Client_2023_RTM.zip` + `Autodesk_VaultClient_2023.6.2_Update.exe` | `2023.6.2` (`-Version`), `28.6.15.0` and `28.6.15.20` | 2 patches applied, in sequence. The warning about two versions is correct for a hotfix. |
| `VP_Client_2024.zip` | `2024.0.0`, `29.0.68.0` | 2 images: 8 DLLs from `ClientCore.msi`, 2 from `VaultPro.msi`. |
| `VP_Client_2024.zip` + `Autodesk_VaultClient_2024.5.2_Update.exe` | `2024.5.2` (`-Version`), `29.5.24.0` and `29.5.24.20` | 2 patches applied to each image. 4 DLLs changed in the hotfix. |
| `Vault_Professional_Client_2021.zip` + `Autodesk_Vault_2021.4.1_Update_(Client).exe` only | Stopped: the patch targets `26.4.7.0` | Correct: the `2021.4` update is necessary first. |
| `VP_Server_2024.zip` | Not run | Vault Server media, no Vault Client files. |

Each DLL has a valid Autodesk signature. A `net48` project built against each version with 0 warnings, and no
Autodesk DLL went to its output folder. After the change to two images, the imports of `2022.6.0` and `2023.6.2` gave
the same bytes as before.

Each import then ran again with `-Force` and `-Documentation` (the `bin\x64` folder of the Vault SDK of that year,
installed from the media). Each version got 9 XML files, and no DLL changed. The SDK of the media is the RTM SDK, so
the update folders have the XML documentation of the RTM.

On 2026-12-05, with installer files from Autodesk Account, on a local computer, with `-Documentation` (the `bin\x64`
folder of the installed Vault SDK of that year):

| Sources | Result | Notes |
| --- | --- | --- |
| `VPC2025_ENU_64bit_DB_002_002.7z` with `-MediaFrameworkFolder` | `2025.0.0`, `30.0.91.0`, `net47` and `net8.0` | `net8.0` DLLs from the Inventor and Revit add-ins of the media. |
| `VPC2025_ENU_64bit_DB_002_002.7z` + `Autodesk_VaultClient_2025.5_Update.exe` with `-MediaFrameworkFolder` | `2025.5.0`, `30.5.43.0`, `net47` and `net10.0` | The patch changed the add-in DLLs from `net8.0` to `net10.0`. |
| `VPC2026_ENU_64bit_DB_002_002.7z` | `2026.0.0`, `31.0.84.0`, `net8.0` | |
| `VPC2026_ENU_64bit_DB_002_002.7z` + `Autodesk_VaultClient_2026.4_Update.exe` | `2026.4.0`, `31.4.59.0`, `net10.0` | |
| `VPC2027_ENU_64bit_DB_002_002.7z` | `2027.0.0`, `32.0.71.0`, `net10.0` | |
| `VPC2027_ENU_64bit_DB_002_002.7z` + `Autodesk_VaultClient_2027.2_Update.exe` | `2027.2.0`, `32.2.162.0`, `net10.0` | |

Each DLL has a valid Autodesk signature, and each framework folder has 10 DLLs and 9 XML files. A project built
against each version with 0 warnings, for each framework of the version (`net48`, `net8.0-windows`,
`net10.0-windows`), and no Autodesk DLL went to its output folder. A `net8.0-windows` project fails to restore
`2026.4.0` (NU1202), and a `net48` project fails to restore `2026.0.0`. Both are correct.
