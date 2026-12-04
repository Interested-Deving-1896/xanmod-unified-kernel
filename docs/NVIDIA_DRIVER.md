The XanMod provider exposes an optional companion-module build for [nvdriver](https://github.com/Interested-Deving-1896/nvdriver).

## Automatic opt-in after a kernel build

Set `NVDRIVER_BUILD=1` when invoking the normal build script:

```bash
NVDRIVER_BUILD=1 DISTRO=debian ARCH=amd64 bash scripts/build.sh
```

The companion build runs only after the kernel package build has completed. It uses the exact in-tree build directory (`build/<distro>/<arch>/src`) as both kernel source and output, and maps `amd64`/`i386` to kernel `x86` and `arm64` to `arm64`. Other architectures fail closed for this optional step. The kernel packages are produced first and are not modified by the companion build.

The source defaults to pinned commit `5879d3b33b13a10df22b403927027ca7c19111af`; overrides require a full 40-character SHA. The helper requires `.config` and `Module.symvers` from that exact build.

## Artifacts and qualification

The companion build emits a separate tar.gz bundle under `output/<distro>/<arch>/nvdriver/<kernel-release>/<kernel-arch>/`, containing `.ko` files, `nvdriver-manifest.json`, and `SHA256SUMS`. The manifest records source commit, kernel release/architecture, config and `Module.symvers` hashes, module hashes, and qualification states. Compile is marked built; load, functional, and hardware qualification remain explicitly not tested.

## Safety

This does not install, sign, load, unload, register DKMS, modify initramfs or boot configuration, or replace another driver. A successful compile is not proof of working GPU support.
