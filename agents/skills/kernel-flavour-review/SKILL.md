---
name: kernel-flavour-review
description: Review XanMod source, patch, configuration, architecture, and build inputs for LKFM qualification.
---

# XanMod Flavour Review

Review the XanMod source revision and vanilla merge-base, patch-series ordering and digests, distro config.base/config.arch layering, XanMod fragments, architecture mapping, and package outputs. A base repository READY sentinel is only an availability hint; it is not qualification evidence.

## Required evidence

1. Immutable upstream source identity and source archive SHA-256.
2. Ordered patch inventory with digests, provenance, and license review.
3. Exact architecture mapping, config fragment digests, and resolved config.
4. Toolchain/build environment identity and deterministic build inputs.
5. Test results and artifact digests bound to the exact source/config/toolchain tuple.
6. Differences from the prior qualified baseline and unresolved risks.

Return findings and a dry-run plan only. Do not publish, mirror, release, install, boot, or change host state. See [LKFM kernel content governance](../../../docs/kernel-content-governance.md) and the [LKFM canonical skill set](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/tree/feat/kernel-agent-skills-content-governance/agents/skills).
