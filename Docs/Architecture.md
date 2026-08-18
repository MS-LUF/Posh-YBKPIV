# Architecture — Posh-YubicoPIV

## Overview

Posh-YubicoPIV is a Windows PowerShell module that wraps `yubico-piv-tool.exe` to manage a
locally (USB-)attached YubiKey's PIV application. It also manages MSI installation of
yubico-piv-tool from the Yubico website. All cmdlets share a single JSON config file containing:

- the Yubico MSI installation URL pattern, with a variable for the required version
- the default installation path of the MSI, or the path to locate the exe after install
- a cmdlet-wrapping section declaring all options/usage of the binary, so that after a binary
  update only the JSON needs to change to support new features/actions
- a logging section describing default log behavior (Windows Event Log or flat file)

---

## Module structure

```
YubicoPIVPwsh/
├── Posh-YBKPIV.psd1                 # Module manifest
├── Posh-YBKPIV.psm1                 # Generic loader (no business logic)
├── Config/
│   └── Posh-YBKPIV.json             # Embedded configuration — install, cmdlet wrapping, logging
├── Public/                           # One exported cmdlet per file
├── Private/
│   ├── Install/                      # MSI discovery/download/install, exe path resolution
│   ├── PivTool/                      # yubico-piv-tool.exe invocation + output parsing
│   ├── Config/                       # Read-ConfigFile and related config helpers
│   └── Logging/                      # Write-PWSHYBKPIVLog and its sinks
├── Docs/                             # Markdown + Mermaid documentation (this folder)
└── Tests/                            # Pester test scripts
    ├── Public/                       # One file per public cmdlet
    └── Private/                      # Grouped by private layer (Install/PivTool/Config/Logging)
```

---

## Naming convention

All cmdlets built for this module use `PWSHYBKPIV` as the noun prefix, following PowerShell's
`Verb-Noun` cmdlet naming rules (approved verbs only, singular nouns): `Verb-PWSHYBKPIVNoun`, e.g.
`Get-PWSHYBKPIVConfig`, `Set-PWSHYBKPIVConfig`, `Write-PWSHYBKPIVLog`. This keeps every exported
(and internal helper) function unambiguous in the global PowerShell function namespace and
consistent with the existing `Write-PWSHYBKPIVLog` logging cmdlet. Apply the same prefix to
internal/private helper functions as well, not just `Public/` cmdlets.

---

## Module loader

`Posh-YBKPIV.psm1` contains zero business logic. It:

1. Declares `$script:ModuleRoot` and `$script:ConfigPath` (`Config\Posh-YBKPIV.json`).
2. Declares `$script:LogLevelSeverity` (the Debug/Information/Warning/Error ordering used by
   `Write-PWSHYBKPIVLog` to compare an entry's `Level` against the configured `MinimumLevel`) and
   the "warn once per session" flags `$script:LoggingConfigWarned` / `$script:LoggingSinkFailed` —
   see [Logging](#logging).
3. Dot-sources all `Private/**/*.ps1` files recursively.
4. Dot-sources all `Public/*.ps1` files, calling `Export-ModuleMember -Function` for each.

There is no module-scoped session pool and no `OnRemove` cleanup handler: every cmdlet talks to a
local device through a local process invocation of `yubico-piv-tool.exe`, so there is no persistent
remote connection to hold open or tear down between calls.

---

## Configuration

Config is a single flat JSON file (`Config/Posh-YBKPIV.json`), read fresh from disk on every
cmdlet invocation via a `Read-ConfigFile`-style private helper — no in-memory cache, matching
Editing the JSON takes effect on the next cmdlet call
without reloading the module. There is no "profile" concept and no dynamic, tab-completed
`-Profile` parameter on any cmdlet: unlike a module that fans a call out across multiple named
remote CA targets, this module manages exactly one local `yubico-piv-tool.exe` install against
whichever YubiKey is attached, so there is nothing to select between at invocation time.

Top-level sections:

| Section | Purpose |
|---|---|
| `installation` | MSI download URL pattern (with a version-number token), default install path, and/or the resolved path to `yubico-piv-tool.exe` after install. |
| `cmdletWrapping` | Declares, per action, the `yubico-piv-tool.exe` options/arguments a cmdlet should pass. Updating this section is how a new binary version's features/flags get picked up without changing PowerShell code. |
| `Logging` | Global logging configuration — see [Logging](#logging) below. |

The concrete schema (built against the `yubico-piv-tool` 2.7.3 man page and release layout,
`Config/Posh-YBKPIV.json`) is:

### `installation`

```json
"installation": {
  "urlTemplate": "https://developers.yubico.com/yubico-piv-tool/Releases/yubico-piv-tool-{version}-{arch}.msi",
  "version": "2.7.3",
  "architecture": "auto",
  "installPath": "C:\\Program Files\\Yubico\\Yubico PIV Tool\\bin\\yubico-piv-tool.exe",
  "installPathWow6432": "C:\\Program Files (x86)\\Yubico\\Yubico PIV Tool\\bin\\yubico-piv-tool.exe"
}
```

- `urlTemplate` — `{version}` and `{arch}` tokens are substituted to build the MSI download URL.
  Bumping to a new upstream release is a one-field edit (`version`); no checksum/signature
  verification is stored in config (chosen scenario: template-only, not the hash-table or hybrid
  alternatives).
- `architecture` — `"auto"` (default) resolves to `win64`/`win32` via
  `[Environment]::Is64BitOperatingSystem`; a caller/admin can force `"win32"` or `"win64"`
  explicitly instead.
- `installPath` / `installPathWow6432` — where the private Install layer looks for the installed
  exe after an MSI install, depending on which architecture was installed.

### `cmdletWrapping`

Normalized catalog: a flat `options` dictionary defines every CLI flag exactly once (its CLI
switch, short form, value type, and allowed values where the man page enumerates them); each
`actions` entry then references option keys by name instead of redefining them. This was chosen
over a denormalized (self-contained per action) or minimal (logic-in-PowerShell) alternative
specifically so a binary update that changes a flag's shape only requires editing one `options`
entry, not every action that uses it.

```json
"cmdletWrapping": {
  "options": {
    "slot": { "cliFlag": "--slot", "short": "-s", "type": "string",
              "allowedValues": ["9a", "9c", "9d", "9e", "f9"], "allowedPattern": "^(8[2-9]|9[0-5])$" },
    "pin":  { "cliFlag": "--pin", "short": "-P", "type": "secureString" }
  },
  "actions": {
    "generate": { "cliAction": "generate", "requiredOptions": ["slot"],
                  "optionalOptions": ["algorithm", "pinPolicy", "touchPolicy", "output", "managementKey", "reader"] },
    "verify-pin": { "cliAction": "verify-pin", "requiredOptions": ["pin"], "optionalOptions": ["reader"] }
  }
}
```

- `options.<name>.type` drives how the generic PivTool invocation helper builds arguments and
  which PowerShell parameter type a cmdlet should expose: `string`/`int` map to plain typed
  parameters, `switch` to a `[switch]` parameter, and `secureString` to a `[SecureString]`
  parameter that is only ever converted to plaintext immediately before invoking
  `yubico-piv-tool.exe` (never logged — see [Logging](#logging)'s secret-redaction rule).
  `allowedValues` and/or `allowedPattern` (used for slot ranges like the `82`-`95` retired-key
  slots, which aren't a fixed enum) back parameter validation.
- All 28 actions documented in the `yubico-piv-tool.1` man page are declared: `version`, `status`,
  `list-readers`, `generate`, `import-key`, `import-certificate`, `request-certificate`,
  `selfsign-certificate`, `delete-certificate`, `delete-key`, `move-key`, `read-certificate`,
  `read-public-key`, `write-object`, `read-object`, `attest`, `test-signature`, `test-decipher`,
  `set-mgm-key`, `pin-retries`, `verify-pin`, `verify-bio`, `change-pin`, `change-puk`,
  `unblock-pin`, `set-chuid`, `set-ccc`, `reset`. Declaring an action in config does not by itself
  create a cmdlet — `Public/` cmdlets are still built (and proposed as architecture scenarios) one
  at a time; the config simply means each new cmdlet's implementation is "look up this action's
  options" rather than hand-rolling flag parsing.

---

## Install layer

`Public/Install-PWSHYBKPIVTool.ps1` and `Private/Install/` implement the `installation` config
section. Three design decisions were made explicitly (see git history for the session where they
were proposed and confirmed) rather than assumed:

- **Download**: `Save-PWSHYBKPIVDownloadFile` calls `Invoke-WebRequest -UseBasicParsing` after
  forcing `[Net.ServicePointManager]::SecurityProtocol` to include `Tls12` — Windows PowerShell
  5.1 does not default to TLS 1.2, which `developers.yubico.com` requires.
- **Elevation**: `Test-PWSHYBKPIVElevated` checks the current session via
  `WindowsPrincipal.IsInRole(Administrator)`. `Install-PWSHYBKPIVTool` fails fast with a clear
  terminating error if not elevated, rather than silently re-launching an elevated child process
  — no surprise UAC prompts, and the check is trivially mockable in tests.
- **Idempotency**: the cmdlet checks `Test-Path` on the resolved install path first and returns
  immediately if `yubico-piv-tool.exe` is already there; `-Force` bypasses the check to
  reinstall/upgrade. `Resolve-PWSHYBKPIVArchitecture` resolves `installation.architecture`
  (`auto`/`win32`/`win64`) via `[Environment]::Is64BitOperatingSystem`, and
  `Get-PWSHYBKPIVInstallPath` picks `installPath` vs `installPathWow6432` accordingly.
  `Invoke-PWSHYBKPIVMsiInstall` runs `msiexec.exe /i <path> /quiet /norestart`, treating exit
  codes `0` and `3010` (success, reboot required) as success.
- `Install-PWSHYBKPIVTool` uses `[CmdletBinding(SupportsShouldProcess)]` since it installs
  software system-wide; `-WhatIf`/`-Confirm` are supported.

---

## PivTool layer

`Private/PivTool/` wraps `yubico-piv-tool.exe` itself, using the `cmdletWrapping` config section.
Two architecture axes were proposed and confirmed explicitly (see git history for the session where
they were presented via multiple scenarios) rather than assumed:

- **Cmdlet exposure**: one hand-written public cmdlet per action (idiomatic naming/discoverability,
  e.g. `Get-PWSHYBKPIVStatus`, `Test-PWSHYBKPIVPin`), but each cmdlet's parameter block is generated
  at runtime from its action's config entry via a `DynamicParam` block, rather than hardcoded
  statically. Adding an option to an existing action, or changing its allowed values/mandatory-ness,
  needs only a JSON edit — the cmdlet picks it up automatically without a code change. A wholly new
  action still needs a new (thin, boilerplate) cmdlet file.
- **Output handling**: the generic invocation core returns yubico-piv-tool.exe's raw output
  (`ExitCode` + `Output`) and throws on a non-zero exit code; each public cmdlet does its own light
  formatting of that raw text, since output shape varies too widely across actions (PEM blobs, free
  text, nothing at all) to generalize into config-declared parsing rules.

**Shared building blocks** (all `Private/PivTool/`):

- `ConvertTo-PWSHYBKPIVParameterName` — maps a `cmdletWrapping.options` camelCase key to its
  PowerShell PascalCase parameter name (e.g. `pinPolicy` → `PinPolicy`). Special-cases any name that
  would collide with a PowerShell common parameter (`Verbose`, `Debug`, `WhatIf`, etc. — added
  automatically by `[CmdletBinding()]`) by prefixing `Tool` (`verbose` → `ToolVerbose`); without
  this, the `verbose` option used by many actions would silently break every cmdlet that offers it,
  since PowerShell rejects a dynamic parameter with the same name as a common parameter.
- `Get-PWSHYBKPIVActionParameter` — called from each public cmdlet's `DynamicParam` block. Reads one
  action's `requiredOptions`/`optionalOptions` and builds a `RuntimeDefinedParameterDictionary`:
  `options.<name>.type` drives the .NET parameter type (`string`/`int`/`switch`/`secureString` →
  `[string]`/`[int]`/`[switch]`/`[SecureString]`); `Mandatory` is set from `requiredOptions`
  membership; `allowedValues` becomes a `ValidateSet`; `allowedPattern` becomes a `ValidatePattern`.
  When **both** are present (e.g. `slot`: the named slots `9a`/`9c`/`9d`/`9e`/`f9` *or* the hex range
  `82`-`95`), they are combined into a single `ValidateScript` expressing that OR — a `ValidateSet`
  and a `ValidatePattern` on the same parameter are ANDed by PowerShell, which would wrongly reject
  every legal value for a field like `slot`.
- `ConvertFrom-PWSHYBKPIVSecureString` — converts a `SecureString` to plain text via
  `Marshal.SecureStringToBSTR`/`ZeroFreeBSTR` (PowerShell 5.1 compatible; `ConvertFrom-SecureString
  -AsPlainText` requires PowerShell 6+). The plaintext exists only long enough to build the
  argument list; yubico-piv-tool.exe's own CLI interface requires secrets as literal command-line
  arguments, so OS-level process-creation auditing (e.g. Sysmon) can still observe them for the
  child process's lifetime — an exposure inherent to the wrapped tool, not something PowerShell-side
  redaction can close.
- `Invoke-PWSHYBKPIVTool` — the generic core every public PivTool cmdlet calls. Validates the action
  exists and all `requiredOptions` are present in the caller's `$PSBoundParameters` (defense in
  depth; the dynamic `Mandatory` parameter should already have enforced this), builds the argument
  list (`--action <cliAction>` plus one `cliFlag [value]` per bound option — `secureString` options
  converted to plain text immediately before being added, `switch` options add only the bare flag
  when `$true`), then runs the exe via `& $ExePath @argumentList 2>&1` and reads `$LASTEXITCODE` since it avoids the classic stdout/stderr deadlock risk of manual
  stream redirection for a one-shot local process.

**Public cmdlets** (added incrementally, one batch of actions at a time; every cmdlet follows the
same shape):

- `Get-PWSHYBKPIVStatus` — wraps `status`. Read-only, no `ShouldProcess`.
- `Get-PWSHYBKPIVVersion` — wraps `version`. Read-only, no `ShouldProcess`.
- `Get-PWSHYBKPIVReader` — wraps `list-readers`. Read-only, no `ShouldProcess`.
- `Test-PWSHYBKPIVPin` — wraps `verify-pin`. Returns `$true`/`$false` rather than throwing (`Test-`
  verb convention), but still supports `-WhatIf`/`-Confirm` since a failed attempt consumes one of
  the YubiKey's limited PIN retries — a real device-state side effect despite the "Test" name.
- `Test-PWSHYBKPIVBio` — wraps `verify-bio`. Same `Test-`/`ShouldProcess` shape as
  `Test-PWSHYBKPIVPin`, since a failed fingerprint match consumes a limited biometric retry.
- `Set-PWSHYBKPIVPin` — wraps `change-pin`. Throws on failure (`Set-` verb convention, unlike the
  boolean-returning `Test-` cmdlets); `ShouldProcess` with `ConfirmImpact 'Medium'` since it
  changes a credential, not just tests one.
- `Set-PWSHYBKPIVPuk` — wraps `change-puk`. Same shape as `Set-PWSHYBKPIVPin`.
- `New-PWSHYBKPIVKey` — wraps `generate`. Overwrites any key already in the target slot with no
  way to recover it, so `ShouldProcess` uses `ConfirmImpact 'High'` (the first cmdlet at this
  level, versus 'Medium' for Install/PIN-and-PUK-change and 'Low' for the Test- verbs). Returns
  the tool's raw output (the generated public key) like the Get- cmdlets, since callers typically
  need it.
- `Remove-PWSHYBKPIVKey` — wraps `delete-key`. `ConfirmImpact 'High'` (irreversible); throws on
  failure, no return value, matching `Remove-` verb convention.
- `Remove-PWSHYBKPIVCertificate` — wraps `delete-certificate`. Same shape as
  `Remove-PWSHYBKPIVKey`.
- `Move-PWSHYBKPIVKey` — wraps `move-key`. `ConfirmImpact 'High'` (can overwrite the destination
  slot's key); throws on failure, no return value, matching `Move-` verb convention.
- `Get-PWSHYBKPIVPublicKey` — wraps `read-public-key`. Read-only, no `ShouldProcess`.
- `Import-PWSHYBKPIVKey` — wraps `import-key`. Overwrites any key already in the target slot with
  no way to recover it, so `ConfirmImpact 'High'`; throws on failure, no return value, matching
  `Import-` verb convention.
- `Import-PWSHYBKPIVCertificate` — wraps `import-certificate`. Same shape as
  `Import-PWSHYBKPIVKey`.
- `Get-PWSHYBKPIVCertificate` — wraps `read-certificate`. Read-only, no `ShouldProcess`.
- `Get-PWSHYBKPIVAttestation` — wraps `attest`. Read-only, no `ShouldProcess`.
- `New-PWSHYBKPIVCertificateRequest` — wraps `request-certificate`. Does not touch the YubiKey's
  slot contents (only reads the existing key and signs a request), but can still overwrite a
  local file via `-Output`, so it keeps `ShouldProcess` with `ConfirmImpact 'Low'` rather than
  dropping it entirely - PSScriptAnalyzer's `PSUseShouldProcessForStateChangingFunctions` flags
  any `New-` verb without it regardless of what actually changes, and the local-file-overwrite
  risk is real even though the device itself is untouched.
- `New-PWSHYBKPIVSelfSignedCertificate` — wraps `selfsign-certificate`. Same `ShouldProcess`
  reasoning as `New-PWSHYBKPIVCertificateRequest` (doesn't touch the slot; the resulting
  certificate would need a separate `Import-PWSHYBKPIVCertificate` to land on the device;
  `ConfirmImpact 'Low'` for the local-file-overwrite case).
- `Test-PWSHYBKPIVSignature` — wraps `test-signature`. Same `Test-`/`ShouldProcess` shape as
  `Test-PWSHYBKPIVPin` (`ConfirmImpact 'Low'`), since a wrong `-Pin` still consumes a PIN retry.
- `Test-PWSHYBKPIVDecryption` — wraps `test-decipher`. Same shape as `Test-PWSHYBKPIVSignature`.
- `Set-PWSHYBKPIVObject` — wraps `write-object`. Overwrites any data already at the target
  object ID with no way to recover it, so `ConfirmImpact 'High'`; throws on failure, no return
  value, matching `Set-` verb convention.
- `Get-PWSHYBKPIVObject` — wraps `read-object`. Read-only, no `ShouldProcess`.
- `Set-PWSHYBKPIVManagementKey` — wraps `set-mgm-key`. `ConfirmImpact 'High'` (a lost management
  key locks out future key/certificate management). Unlike other `Set-` cmdlets in this module it
  returns the tool's raw output rather than nothing, since yubico-piv-tool.exe generates and
  prints a random new key when `-NewManagementKey` isn't supplied - silently discarding that
  output would lose the only copy of the new key.
- `Set-PWSHYBKPIVRetryCount` — wraps `pin-retries`. Named around "retry count" rather than
  "PinRetries" (the action's own JSON key) because `PSScriptAnalyzer`'s `PSUseSingularNouns`
  rejects a plural noun in a cmdlet name; the singular name is also more accurate, since the
  action sets both the PIN and PUK retry counters together. `ConfirmImpact 'High'`, since
  yubico-piv-tool.exe resets the PIN and PUK to their factory default values as a side effect.
- `Set-PWSHYBKPIVChuid` — wraps `set-chuid`. `ConfirmImpact 'High'`: the CHUID is part of how
  PIV-aware software (e.g. Windows smart card logon) recognizes and caches the card, so replacing
  it can affect existing enrollments.
- `Set-PWSHYBKPIVCcc` — wraps `set-ccc`. Same `ConfirmImpact 'High'` reasoning as
  `Set-PWSHYBKPIVChuid`.
- `Reset-PWSHYBKPIVDevice` — wraps `reset`, the single most destructive action in the module: it
  wipes every key, certificate, and PIN/PUK/management-key value, restoring factory defaults.
  yubico-piv-tool.exe only permits it once both the PIN and PUK retry counters are exhausted.
  `ConfirmImpact 'High'` (the ceiling PowerShell offers - there is no higher tier to reach for
  even though this is more severe than every other 'High' cmdlet in the module).
- `Unblock-PWSHYBKPIVPin` — wraps `unblock-pin`. Requires the current PUK (`-Puk`, one of the
  `puk`/`newPuk` catalog entries added for `Set-PWSHYBKPIVPuk`) and sets a new PIN (`-NewPin`).
  `ConfirmImpact 'Medium'`, matching `Set-PWSHYBKPIVPin`/`Set-PWSHYBKPIVPuk`, since a wrong PUK
  consumes a PUK retry and exhausting the PUK leaves only `Reset-PWSHYBKPIVDevice` as a recovery
  path.

This completes cmdlet coverage for all 28 `yubico-piv-tool.exe` actions.

Every cmdlet verifies `Test-Path` on the resolved exe before invoking it, throwing a clear
"run Install-PWSHYBKPIVTool first" error rather than letting the call operator fail with a generic
command-not-found error.

**Catalog fix found while building the PIN/PUK cmdlets:** yubico-piv-tool.exe reuses the same
`-P`/`--pin` and `-N`/`--new-pin` CLI flags for both `change-pin` (current/new PIN) and
`change-puk` (current/new PUK) — the flag names don't change meaning, the *action* does. The
original catalog reused the `pin`/`newPin` option entries verbatim for `change-puk`'s
`requiredOptions`, which would have generated a `Set-PWSHYBKPIVPuk -Pin -NewPin` signature: a
cmdlet that changes the PUK but names its parameters "Pin". Added distinct `puk`/`newPuk` catalog
entries (same `cliFlag`/`short`/`type` as `pin`/`newPin`, different option name) and pointed
`change-puk` at them; `unblock-pin` (current PUK + new PIN, not yet wrapped by a cmdlet) was
corrected the same way ahead of time, to `["puk", "newPin"]`.

### Comment-based help

Every cmdlet carries a full comment-based help block: `.SYNOPSIS`, `.DESCRIPTION`, `.PARAMETER`
for each parameter (including every config-declared dynamic one), `.INPUTS`, `.OUTPUTS`, `.NOTES`,
`.EXAMPLE`, and `.LINK`.

Dynamic parameters raise a real limitation: PowerShell's help engine does not invoke a cmdlet's
`DynamicParam` block when building `Get-Help` output, so a dynamically-declared parameter never
appears in `Get-Help`'s `SYNTAX`/`PARAMETERS` sections even when a matching `.PARAMETER` entry
exists in the comment block (confirmed empirically: `Get-Command <Cmdlet> -Syntax` resolves
dynamic parameters correctly, `Get-Help <Cmdlet> -Full` does not). Three options were weighed:

1. **Complete comment-based help + `Get-Command -Syntax` pointer (chosen).** Keep `.PARAMETER`
   entries for every dynamic parameter as best-effort source documentation, and add a `.NOTES` line
   on every cmdlet with a `DynamicParam` block pointing at `Get-Command <Cmdlet> -Syntax` as the
   authoritative, always-current parameter list. No new dependency, nothing generated, nothing that
   can drift from the JSON config silently.
2. External MAML help via PlatyPS. Rejected: PlatyPS's markdown generation relies on the same
   `Get-Help` mechanism that can't see dynamic parameters, so the dynamic parameters would still
   need hand-maintaining in markdown, plus a generated `en-US\*-help.xml` that can silently go
   stale if regeneration is forgotten after a cmdlet or config edit.
3. A custom `Show-PWSHYBKPIVActionHelp` cmdlet reading `Config\Posh-YBKPIV.json` directly. Rejected
   for now: guaranteed never to drift (JSON stays the single source of truth), but it is a second
   help surface outside `Get-Help`, and is itself a new cmdlet requiring its own design/tests -
   worth reconsidering if the option catalog grows enough that hand-written `.PARAMETER` prose
   becomes a maintenance burden.

`.LINK` entries point to the Yubico Actions reference
(`https://developers.yubico.com/yubico-piv-tool/Actions/`) plus the names of closely related
cmdlets (e.g. `Get-PWSHYBKPIVCertificate` links to `Import-PWSHYBKPIVCertificate` and
`Remove-PWSHYBKPIVCertificate`), giving `RELATED LINKS` cross-navigation in `Get-Help` output.

---

## Logging

Every public cmdlet calls `Write-PWSHYBKPIVLog` (Private/Logging layer) at its entry point (Debug,
with `$PSBoundParameters` attached) and around each `yubico-piv-tool.exe` operation (Information on
success, Error on failure). Logging is global configuration read from `Config.Logging`.

**Key design points:**

- **Opt-in, never breaks configs written before this feature**: `Get-LoggingConfig` treats an absent
  `Logging` key as `Enabled: false` and defaults every other field, so callers never null-check.
- **Never throws.** `Write-PWSHYBKPIVLog`, `Write-FileLogEntry`, and `Write-EventLogEntry` each
  wrap their work in `try/catch`; a sink failure is surfaced once per session via `Write-Warning`
  (`$script:LoggingSinkFailed`) and silently skipped afterwards — a broken logging destination must
  never interrupt the cmdlet's actual `yubico-piv-tool.exe` work.
- **Identity**: every entry carries
  `[System.Security.Principal.WindowsIdentity]::GetCurrent().Name`, so audit trails tie back to who
  ran the action.
- **Secret redaction**: when a cmdlet passes `-BoundParameters $PSBoundParameters` (typically only on
  its Debug-level entry-point log), any key matching `Credential|Password|Secret|Token|PIN|PUK` is
  replaced with `<redacted>` before being appended to the message
- **Debug has no Windows Event Log equivalent**: `Write-EventLogEntry` writes Debug-level entries
  using `EventIdInformation`/`EntryType.Information` with a `[DEBUG] ` message prefix, since Event
  Log has no Debug entry type.
