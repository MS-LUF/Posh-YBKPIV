# Changelog

All notable changes to Posh-YBKPIV are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/) (pre-1.0: the public cmdlet surface may still
change between minor versions).

## [0.10.0] - 2026-08-19

### Added

- `Write-PWSHYBKPIVPinRetryWarning` (private PivTool layer): inspects a caught yubico-piv-tool.exe
  failure's text for its two known verify-pin/verify-bio phrasings and emits a `Write-Warning` -
  independent of the module's opt-in `Logging` config - when the PIN retry count is low or has
  hit zero. `Test-PWSHYBKPIVPin`, `Test-PWSHYBKPIVBio`, `Test-PWSHYBKPIVSignature`, and
  `Test-PWSHYBKPIVDecryption` all call it from their `catch` blocks before returning `$false`, so
  a PIN that is now blocked (and needs `Unblock-PWSHYBKPIVPin` or `Reset-PWSHYBKPIVDevice` to
  recover) is no longer silently indistinguishable from an ordinary wrong-PIN result. The `$true`/
  `$false` return contract of all four cmdlets is unchanged.

## [0.9.6] - 2026-08-19

### Fixed

- `Invoke-PWSHYBKPIVTool` (private PivTool layer): `yubico-piv-tool.exe` writes routine status
  text - including success messages like "Successfully set new management key." - to stderr as
  well as stdout. Merging streams via `2>&1` wrapped those stderr lines in `ErrorRecord` objects,
  which PowerShell then displayed as an error even though the exit code was 0 and the operation
  had succeeded (most visibly on `Set-PWSHYBKPIVManagementKey`). Output is now flattened to plain
  strings regardless of source stream, so only `$LASTEXITCODE` determines success or failure.

## [0.9.5] - 2026-08-18

### Added

- `CHANGELOG.md` (this file).

## [0.9.1] - 2026-08-18

### Added

- Full comment-based help (`.SYNOPSIS`, `.DESCRIPTION`, `.PARAMETER` for every parameter including
  config-driven dynamic ones, `.INPUTS`, `.OUTPUTS`, `.NOTES`, `.EXAMPLE`, `.LINK`) on all 29
  exported cmdlets. Since PowerShell's help engine does not resolve `DynamicParam`-declared
  parameters, each cmdlet's `.NOTES` points to `Get-Command <Cmdlet> -Syntax` as the authoritative,
  always-current parameter list.
- `ProjectUri` and `LicenseUri` (Artistic License) in the module manifest's `PrivateData.PSData`.

## [0.9.0] - 2026-08-18

### Added

- `Reset-PWSHYBKPIVDevice`, `Set-PWSHYBKPIVCcc`, `Set-PWSHYBKPIVChuid`, `Unblock-PWSHYBKPIVPin` —
  final batch of PivTool cmdlets, completing cmdlet coverage for all 28 `yubico-piv-tool.exe`
  actions.

## [0.8.0] - 2026-08-18

### Added

- `Get-PWSHYBKPIVObject`, `Set-PWSHYBKPIVManagementKey`, `Set-PWSHYBKPIVObject`,
  `Set-PWSHYBKPIVRetryCount` — data object and management-key cmdlets.

### Fixed

- `Config/Posh-YBKPIV.json`: `change-puk` and `unblock-pin` reused the `pin`/`newPin` catalog
  entries, which would have produced a `Set-PWSHYBKPIVPuk -Pin -NewPin` signature (a cmdlet that
  changes the PUK but names its parameters "Pin"). Added distinct `puk`/`newPuk` catalog entries
  and pointed both actions at them.

## [0.7.0] - 2026-08-18

### Added

- `New-PWSHYBKPIVSelfSignedCertificate`, `Test-PWSHYBKPIVDecryption`, `Test-PWSHYBKPIVSignature` —
  self-signed certificate and crypto self-test cmdlets.

## [0.6.0] - 2026-08-18

### Added

- `Get-PWSHYBKPIVAttestation`, `Get-PWSHYBKPIVCertificate`, `Import-PWSHYBKPIVCertificate`,
  `Import-PWSHYBKPIVKey`, `New-PWSHYBKPIVCertificateRequest` — certificate and key I/O cmdlets.

## [0.5.0] - 2026-08-18

### Added

- The generic `yubico-piv-tool.exe` wrapping layer (`Private/PivTool/`): config-driven
  `DynamicParam` parameter resolution, SecureString-to-plaintext conversion, and the core
  `Invoke-PWSHYBKPIVTool` process invocation helper.
- First batch of PivTool cmdlets built on that layer: `Get-PWSHYBKPIVPublicKey`,
  `Get-PWSHYBKPIVReader`, `Get-PWSHYBKPIVStatus`, `Get-PWSHYBKPIVVersion`, `Move-PWSHYBKPIVKey`,
  `New-PWSHYBKPIVKey`, `Remove-PWSHYBKPIVCertificate`, `Remove-PWSHYBKPIVKey`, `Set-PWSHYBKPIVPin`,
  `Set-PWSHYBKPIVPuk`, `Test-PWSHYBKPIVBio`, `Test-PWSHYBKPIVPin`.

## [0.2.0] - 2026-08-18

### Added

- Module skeleton: `Posh-YBKPIV.psd1`/`.psm1` loader, `Config/Posh-YBKPIV.json`, the
  configuration layer (`Read-PWSHYBKPIVConfigFile`), the logging layer (`Write-PWSHYBKPIVLog` and
  its File/Event Log sinks), and the install layer.
- `Install-PWSHYBKPIVTool` — first public cmdlet, installing `yubico-piv-tool.exe` via its
  Yubico-published MSI.
