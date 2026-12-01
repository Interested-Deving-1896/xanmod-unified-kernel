# LKF and LKM integration plan

## Current role
XanMod Unified Kernel owns XanMod upstream source and patch provenance, distro/architecture configuration layering, package generation, OCI artifacts, BDFS integration, and release policy.

## Proposed relationship
- LKF: optional generic build/remix backend.
- XanMod Unified Kernel: authoritative owner of XanMod source identity, upstream patch series, config fragments, BDFS integration, architecture policy, package metadata, and release acceptance.
- LKM: post-build host-side manager for validated artifacts, never an implicit CI installer.
- Assurance: independent checks for patch integrity, Kconfig validity, package correctness, bootability, security, performance, and regression.

## Existing integration
The repository already has an opt-in .github/workflows/lkf-remix.yml. This is experimental, not proof of equivalence with the native XanMod build pipeline.

## Migration and acceptance gates
1. Keep XanMod source selection and upstream patch-series provenance authoritative here.
2. Ensure LKF does not fetch or apply a second copy of the XanMod patch series when given a prepared source tree.
3. Preserve distro/architecture config layering and BDFS Kconfig integration.
4. Pin LKF to a reviewed immutable tag or commit for release builds; floating main is development-only.
5. Compare native and LKF builds for effective configuration, patch order, local version, module ABI, package metadata, and artifacts.
6. Test package installation in disposable environments and validate OCI output independently.
7. Require SBOM/provenance, checksums, boot smoke tests where available, and performance/regression evidence before release promotion.
8. Use LKM only for explicit host-side operations with known-good-kernel preservation and rollback safeguards.

CI builds must never install onto the runner, update bootloader state, reboot, or remove the last known-good kernel. Native build/release workflows remain authoritative until parity evidence passes review.
