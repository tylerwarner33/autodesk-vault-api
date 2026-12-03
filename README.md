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

For a project that builds for more than one release, use a property (ex. `Version="$(VaultVersion).*"`).
With central package management, a floating version also needs `CentralPackageFloatingVersionsEnabled`.

## Versions

The version is `<product year>.<update>.<patch>`. All packages of a release have the same version and depend on each other with that exact version.

| Vault | Framework |
| --- | --- |
| 2020 | `net47` |
| 2021 | `net47` |
| 2022 | `net47` |
| 2023 | `net47` |
| 2024 | `net47` |
| 2025 | `net47` |
| 2026 | `net8.0` |
| 2027 | `net10.0` |

Each supported release (the current release and the three before it) follows the newest Autodesk update.
The 2020 to 2023 packages get no more updates.

The framework is the one of the Vault Client assemblies. A prerelease (ex. `2027.2.0-beta.1`) is not selected by a floating version, so give its full version.

## Contributing

To build or publish the packages, read [Development](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/Docs/Development.md) and [Publishing](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/Docs/Publishing.md).

## License

[MIT](https://github.com/tylerwarner33/autodesk-vault-api/blob/main/LICENSE) for the source code, scripts, and documentation of this repository only.
It does not apply to Autodesk files, which include the Vault assemblies and their XML documentation.
Those files are the property of Autodesk, Inc. and are subject to Autodesk's license terms. This project grants no rights to them.
Autodesk and Vault are trademarks of Autodesk, Inc.
