# TUXEDO hardware support integration

## Source repositories

- [tuxedo-drivers](https://github.com/Interested-Deving-1896/tuxedo-drivers) is a read-only GitHub mirror of [TUXEDO's GitLab driver package](https://gitlab.com/tuxedocomputers/development/packages/tuxedo-drivers). Its external modules build against an explicit kernel build tree and it includes Debian/RPM packaging targets.
- [tuxedo_linux](https://github.com/Interested-Deving-1896/tuxedo_linux) is a read-only GitHub mirror of TUXEDO's vendor kernel source. Its default branch is `tuxedo-6.5-22.04`; contributions belong at [TUXEDO's GitLab Linux project](https://gitlab.com/tuxedocomputers/development/packages/linux).

## XanMod integration

Integrate TUXEDO drivers as optional external modules. Keep the complete vendor kernel source separate from XanMod's source and patch stack.

- Pin source revisions and preserve license/copyright notices.
- Build each module against the exact XanMod kernel build output and matching headers.
- Check Kconfig dependencies, symbol/API compatibility, architecture, compiler and module ABI.
- Keep vendor-specific patches isolated; do not silently apply them to XanMod.
- Package modules separately and bind each package to the exact kernel ABI.
- Require isolated CI build evidence and a supported-hardware runtime test before declaring compatibility.

## Guardrails and status

Do not replace a running kernel, load modules on developer hosts, alter Secure Boot/firmware, or publish releases automatically. GitHub copies are read-only mirrors; upstream contributions belong in TUXEDO's GitLab projects. The vendor's 6.5/22.04 branch is not proof of compatibility with current XanMod releases.

This document records intended integration only; no driver port, package build or hardware test is claimed.
