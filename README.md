# Posh-YBKPIV

**Version 0.10.0**

A Windows PowerShell module that wraps `yubico-piv-tool.exe` to manage a locally (USB-)attached
YubiKey's PIV application, and manages MSI installation of `yubico-piv-tool` itself.

---

## Requirements

- Windows PowerShell 5.1 or PowerShell 7+ on Windows
- A locally attached YubiKey
- `yubico-piv-tool.exe` (the module can install it; see `Docs/Architecture.md` for the
  installation config schema)

---

## Status

Pre-release, but functionally complete: every `yubico-piv-tool.exe` action (see
[Actions](https://developers.yubico.com/yubico-piv-tool/Actions/)) has a corresponding cmdlet, on
top of the module skeleton (manifest, loader, configuration layer, logging layer, install layer)
and the generic `yubico-piv-tool.exe` wrapping layer (`Private/PivTool/`). Every cmdlet ships full
comment-based help (`Get-Help <Cmdlet> -Full`); for dynamic (config-driven) parameters, use
`Get-Command <Cmdlet> -Syntax` for the authoritative, current parameter list, since PowerShell's
help engine does not resolve `DynamicParam`-declared parameters (see `Docs/Architecture.md#pivtool-layer`).
See `Docs/Architecture.md` for the full design.

Cmdlets, grouped by area:

| Area | Cmdlets |
| --- | --- |
| Install | `Install-PWSHYBKPIVTool` |
| Info | `Get-PWSHYBKPIVStatus`, `Get-PWSHYBKPIVVersion`, `Get-PWSHYBKPIVReader` |
| Keys | `New-PWSHYBKPIVKey`, `Remove-PWSHYBKPIVKey`, `Move-PWSHYBKPIVKey`, `Import-PWSHYBKPIVKey`, `Get-PWSHYBKPIVPublicKey` |
| Certificates | `Get-PWSHYBKPIVCertificate`, `Import-PWSHYBKPIVCertificate`, `Remove-PWSHYBKPIVCertificate`, `New-PWSHYBKPIVCertificateRequest`, `New-PWSHYBKPIVSelfSignedCertificate`, `Get-PWSHYBKPIVAttestation` |
| PIN / PUK / management key | `Test-PWSHYBKPIVPin`, `Set-PWSHYBKPIVPin`, `Unblock-PWSHYBKPIVPin`, `Set-PWSHYBKPIVPuk`, `Set-PWSHYBKPIVRetryCount`, `Set-PWSHYBKPIVManagementKey`, `Test-PWSHYBKPIVBio` |
| Crypto self-test | `Test-PWSHYBKPIVSignature`, `Test-PWSHYBKPIVDecryption` |
| Data objects | `Get-PWSHYBKPIVObject`, `Set-PWSHYBKPIVObject`, `Set-PWSHYBKPIVChuid`, `Set-PWSHYBKPIVCcc` |
| Device | `Reset-PWSHYBKPIVDevice` |

---

## Installation

Import the module directly from the repository root:

```powershell
Import-Module .\Posh-YBKPIV.psd1
```

---

## Installation from PSGallery

```powershell
Install-Module Posh-YBKPIV
```

---

## Testing

```powershell
Invoke-Pester -Path .\Tests -Tag Unit
```

## Documentation

See `Docs/Architecture.md` for the module's architecture, configuration schema, and logging
design, and `CHANGELOG.md` for the release history.
