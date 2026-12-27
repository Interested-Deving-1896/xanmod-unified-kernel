# XanMod Linux 7.5 Driver Core Qualification

This contract records XanMod-specific evidence for the Linux 7.5 Driver Core changes. It is not a claim that the current XanMod source, build or package has incorporated Linux 7.5.

## Upstream anchors and scope

- Driver Core merge: [f2ff61f518c31c511059a2891418024190ad34ae](https://github.com/torvalds/linux/commit/f2ff61f518c31c511059a2891418024190ad34ae).
- Related DRM/Rust integration: [361e242db296dd387eda145115d146b65919e665](https://github.com/torvalds/linux/commit/361e242db296dd387eda145115d146b65919e665).
- Secondary overview: https://www.phoronix.com/news/Linux-7.5-Driver-Core.

The change set covers driver-override admission, core lifetime/deferred-probe fixes, compiler annotations, Rust driver lifecycle and devres safety, Rust PCI, SR-IOV and VFIO infrastructure.

## Upstream source-readiness snapshot (2026-12-27)

The official `xanmod/linux` GitLab project currently exposes the `7.3` branch as its default branch. Its latest observed tag is `7.3.11-xanmod1`, commit `519d720f0e1f757760916b2aa67ef1994bffbf33` (2026-12-25). The observed supported branch set includes `7.3`, `6.18` and `6.18-rt`; no `7.5` branch or tag was present in the checked branch/tag listings.

The wrapper's `kernel/fetch.sh` resolves branch names from the official GitLab API. Its hardcoded fallback is used only when that API is unavailable or explicitly disabled. The fallback must track the last verified upstream branch set; it is not a declaration of Linux 7.5 support. Re-check upstream before updating this snapshot. Until an upstream 7.5 branch/tag and exact source commit exist, this PR remains a qualification contract and must not claim XanMod 7.5 source inclusion. The unified build entry points and workflow defaults now use the verified `7.3` branch when no branch is supplied. The build pipeline resolves the XanMod patch series and writes `patches/VERSION` before fetching the matching vanilla source tree; cached builds still refresh missing version metadata. These changes repair source selection and ordering only and do not add Linux 7.5 code.

## XanMod evidence requirements

Bind every claim to:
- exact upstream source base commit (the source commit) and XanMod branch/patch queue digest;
- kernel release, architecture and config digest;
- compiler and Rust toolchain versions;
- build identity and artifact SHA-256;
- source/config/build evidence for each capability;
- actual driver opt-in evidence, separated from the global compatibility escape hatch.

The default policy requires each driver to opt in to `driver_override`. The `allow_driver_override` boot parameter is an expert escape hatch; otherwise disallowed matches taint both kernel and driver module. Do not describe the global parameter as equivalent to a driver's explicit opt-in.

Rust SR-IOV infrastructure does not establish that any particular XanMod driver exposes SR-IOV. Rust VFIO abstractions do not establish that a GPU, NIC or other PCI device is safe or supported for assignment. Validate PF/VF lifetime and DMA ownership requirements against the exact driver implementation.

## Qualification matrix

| Capability | XanMod proof |
|---|---|
| Driver override | Exact driver opt-in, source revision and taint policy |
| Rust lifecycle | Exact kernel API and lifetime-safe teardown |
| PCI | Helper availability and config evidence |
| SR-IOV | PF/VF callbacks, registration, shared-data lifetime and teardown |
| VFIO | DMA ownership predicates, SR-IOV constraints and concrete driver |
| Core fixes | Source presence and applicable build/test evidence |

Missing or conflicting evidence is indeterminate. Keep upstream merge status, XanMod source inclusion, configuration, compilation, runtime behavior and physical qualification separate.

## Safety

No automated sysfs writes to `driver_override`, `bind`, `unbind` or `sriov_numvfs`; no forced binding, device detachment, VF provisioning, VFIO assignment, boot changes, module loading, host installation, reboot, release or deployment. Preserve default-deny behavior. BDFS is a read-only consumer, not a device-control plane. Liqxanmod coordinates shared evidence; XanMod owns its source/patch/config/build/artifact proof. Independent review is required before promotion.
