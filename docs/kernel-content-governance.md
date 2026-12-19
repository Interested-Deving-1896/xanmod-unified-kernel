# XanMod content governance and LKFM integration

## Role

XanMod remains responsible for its own flavour-specific source composition, configuration, build, and packaging. LKFM owns cross-flavour source identity, provenance, qualification policy, and downstream artifact eligibility.

## Inputs to record

- XanMod source, patch extraction, config layering, and Debian package builds.
- Immutable source commit/tag and verified source archive digest.
- Supported distribution, release, architecture, kernel `ARCH`, and toolchain mapping.
- Exact ordered patch list with per-patch digest, origin, license/provenance, and application status.
- Configuration fragments and resolved configuration digest.
- Build recipe, toolchain/container image identity, test results, and output artifact digests.

## Local review requirements

Review the XanMod source revision and vanilla merge-base, patch-series ordering and digests, distro config.base/config.arch layering, XanMod fragments, architecture mapping, and package outputs. A base repository READY sentinel is only an availability hint; it is not qualification evidence.

## Content distribution

FSA's `push-kernel-content.yml` is a reference for version metadata and architecture fan-out only. Its current implementation uses a fixed checkout path, a legacy version fallback, write-capable credentials, and direct Git pushes. Do not invoke it from an agent skill or treat its `READY` marker as a qualification result.

A future integration should consume an LKFM-reviewed content manifest and produce a deterministic dry-run plan before any write. Publication must be a separate, least-privilege, explicitly approved operation. No direct-to-main publishing or mirror propagation is implied by this documentation.

## Safety

Agents may inspect and draft reviewable changes. They must not install/load kernels or modules, modify bootloader/EFI/NVRAM, flash firmware, reboot, invoke kexec, publish releases, or rotate credentials. Missing provenance, unknown license, incomplete tests, or ambiguous source identity must remain blocked/indeterminate.
