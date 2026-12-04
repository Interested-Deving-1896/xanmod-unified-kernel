# Optional nvdriver companion-module build

This provider can build [nvdriver](https://github.com/Interested-Deving-1896/nvdriver) against a completed XanMod kernel build. The driver remains a separate optional artifact; it is not merged into kernel source or installed by this integration.

Run from the repository root:

```bash
KERNEL_SOURCES=/path/to/linux-source \
KERNEL_OUTPUT=/path/to/linux-build \
KERNEL_ARCH=x86 \
make -f integrations/nvdriver/Makefile nvdriver-build
```

Use `KERNEL_ARCH=arm64` for ARM64. Both paths must refer to the exact source and output from the kernel build being targeted. The output must contain `.config` and `Module.symvers`.

The build pins nvdriver by default to commit `5879d3b33b13a10df22b403927027ca7c19111af`. Set `NVDRIVER_REF` to another reviewed full 40-character commit SHA to override it. `NVDRIVER_DIR` controls the cache location.

The target invokes only nvdriver's `modules` target. It does not package, install, register DKMS, update initramfs, sign, load, unload, or select a driver. A successful compile does not prove module-load, GPU-functionality, or hardware compatibility.

This repository remains the tertiary kernel provider. LiqXanMod owns shared orchestration and provider priority; this local adapter only consumes a completed XanMod kernel build output. The existing kernel packaging and installation paths are unchanged.
