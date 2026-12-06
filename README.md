# Autodesk Vault API

Multi-version NuGet packages for the Autodesk Vault API reference assemblies.

## Packages

Each package ID starts with `TylerWarner.Vault.Api.`, and each package brings its dependencies.

| Package | Assembly | Depends on |
| --- | --- | --- |
| `Connectivity.Extensibility.Framework` | `Autodesk.Connectivity.Extensibility.Framework` | - |
| `Connectivity.WebServices` | `Autodesk.Connectivity.WebServices` | `Connectivity.Extensibility.Framework` |
| `Connectivity.WebServices.WCF` | `Autodesk.Connectivity.WebServices.WCF` | `Connectivity.WebServices` |
| `DataManagement.Client.Framework` | `Autodesk.DataManagement.Client.Framework` | - |
| `DataManagement.Client.Framework.Forms` | `Autodesk.DataManagement.Client.Framework.Forms` | `DataManagement.Client.Framework` |
| `DataManagement.Client.Framework.Vault` | `Autodesk.DataManagement.Client.Framework.Vault` | `Connectivity.Extensibility.Framework`, `Connectivity.WebServices`, `DataManagement.Client.Framework`, `DataManagement.Client.Framework.Forms` |
| `DataManagement.Client.Framework.Vault.Forms` | `Autodesk.DataManagement.Client.Framework.Vault.Forms` | `Connectivity.Extensibility.Framework`, `Connectivity.WebServices`, `DataManagement.Client.Framework`, `DataManagement.Client.Framework.Forms`, `DataManagement.Client.Framework.Vault` |
| `Connectivity.Explorer.Extensibility` | `Autodesk.Connectivity.Explorer.Extensibility` | `Connectivity.Extensibility.Framework`, `DataManagement.Client.Framework.Vault` |
| `Connectivity.Explorer.ExtensibilityTools` | `Autodesk.Connectivity.Explorer.ExtensibilityTools` | `Connectivity.Explorer.Extensibility`, `Connectivity.Extensibility.Framework`, `Connectivity.WebServices`, `DataManagement.Client.Framework.Vault` |
| `Connectivity.JobProcessor.Extensibility` | `Autodesk.Connectivity.JobProcessor.Extensibility` | `Connectivity.WebServices`, `DataManagement.Client.Framework.Vault` |

The assemblies are for compile time only. Nothing is copied to your output folder, because the Vault Client supplies them at run time.

## Usage

```xml
<ItemGroup>
	<PackageReference Include="TylerWarner.Vault.Api.Connectivity.Explorer.Extensibility" Version="2027.*" />
</ItemGroup>
```

A floating version (ex. `2027.*`) gives the newest update. An add-in that must load in each update of a release builds against the RTM version (ex. `Version="2027.0.0"`): an assembly built against a newer update can need API members that an older Vault Client does not have.

For a project that builds for more than one release, use a property (ex. `Version="$(VaultVersion).*"` or `Version="$(VaultVersion).0.0"`).
With central package management, a floating version also needs `CentralPackageFloatingVersionsEnabled`.

## Versions

The version is `<product year>.<update>.<patch>`. All packages of a release have the same version and depend on each other with that exact version.

| Vault | Frameworks |
| --- | --- |
| 2020 to 2024 | `net47` |
| 2025.0 to 2025.4 | `net47` and `net8.0` |
| 2025.5 and later | `net47` and `net10.0` |
| 2026.0 to 2026.3 | `net8.0` |
| 2026.4 and later | `net10.0` |
| 2027 | `net10.0` |

`net47` is the framework that Autodesk compiled the DLLs for. Vault needs .NET Framework 4.8 to run, and a `net48` project uses these packages.

Each release has two versions: the RTM (`<year>.0.0`) and the newest Autodesk update. Each supported release (the current release and the three before it) follows the newest update.
The 2020 to 2023 packages get no more updates.

The frameworks are the ones of the Autodesk assemblies:

- **Vault 2025** has two sets. The Vault Client and its Explorer and Job Processor extensions use .NET Framework (`net47`). The Vault add-ins of Inventor, AutoCAD, and Revit 2025 use .NET 8 (from 2025.5, .NET 10). NuGet gives your project the set of its target framework.
- **Vault 2026 and later** extensions and CAD add-ins use .NET only. Autodesk no longer supports .NET Framework for them.
- **Vault 2025.5 and 2026.4** moved from .NET 8 to .NET 10. A floating version (ex. `2026.*`) selects the newest update, so a .NET 8 project must stay below that update (ex. `Version="[2026.0.0,2026.4.0)"`).

A prerelease (ex. `2027.2.0-beta.1`) is not selected by a floating version, so give its full version.

## Contributing

To build or publish the packages, read [Development](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/Docs/Development.md) and [Publishing](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/Docs/Publishing.md).

## License

[MIT](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/LICENSE) for the source code, scripts, and documentation of this repository only.
It does not apply to Autodesk files, which include the Vault assemblies and their XML documentation.
Those files are the property of Autodesk, Inc. and are subject to Autodesk's license terms. This project grants no rights to them.
Autodesk and Vault are trademarks of Autodesk, Inc.
