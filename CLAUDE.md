# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Standalone PowerShell scripts for Windows / AD / VDI administration. Unlike the companion module
repos these are individual `.ps1` files, not a packaged module.

## Layout

```
MISC/   # endpoint utilities
VDI/    # AD delegation + Horizon operations
```

- **`VDI/`** — `New-VDIOU.ps1` (create an OU with granular permission delegation),
  `Set-VDIOUPermissions.ps1` (same delegation applied to an existing OU),
  `Set-VDIProfilePermissions.ps1` (repair a user's profile folder ACL),
  `Invoke-IvantiAgentMaintenance.ps1` (Ivanti/AppSense agent maintenance across a Horizon pool).
- **`MISC/`** — `Get-MappedPrinters.ps1`, `Get-SoftPrinter.PS1`, `Set-SoftPrinter.ps1`.

`.gitignore` excludes `MISC/Get-OneDriveHealth.ps1` — third-party, not published here.

## Conventions

- Each script is self-contained, `[CmdletBinding()]`, parameter-driven, with comment-based help,
  colour-coded console output, and detailed error handling.
- **AD replication awareness**: provisioning scripts include wait/retry logic (a `MaxWaitSeconds`
  parameter) so a newly created object has replicated before the script acts on it.
- Credential retrieval belongs to the `DE.SecretManagement` module, not these scripts. Earlier
  copies of `Get-DSSCredential.ps1` / `Start-ProcessAsUser.ps1` that lived here have been retired
  in favour of the module versions.
- Dependencies: `ActiveDirectory` (RSAT), VMware PowerCLI + Horizon module, `DE.SecretManagement`.
  Assumes domain-joined execution; domain defaults to the `corp.example.org` placeholder.
- The printer scripts depend on an `ORGLBP` environment variable set upstream by Ivanti — they
  will no-op without it.
