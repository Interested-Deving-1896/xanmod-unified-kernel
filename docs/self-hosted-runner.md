# Runner Strategy for Kernel Build Repos

Kernel builds (`xan-mod-linux-kernel`, `xanmod-unified-kernel`) cannot run on
standard shared runners — a full kernel compile takes 20–40 minutes on 8 cores
and produces ~15 GB of artifacts.

## Runner options

### Option A — GitLab SaaS large runners (requires Premium/Ultimate)

The current `.gitlab-ci.yml` files use:

```yaml
tags: [saas-linux-xlarge-amd64]
```

`saas-linux-xlarge-amd64` provides 8 vCPUs / 32 GB RAM and is available on
GitLab Premium and Ultimate plans. On the free plan these jobs will be stuck
in "pending" indefinitely.

**To use:** Upgrade the `openos-project` group to Premium, or use a GitLab
trial. No runner registration needed.

### Option B — Self-hosted runner (free plan compatible)

Register a GitLab Runner on a machine with sufficient resources.

**Minimum requirements:**

| Resource | Minimum | Recommended |
|---|---|---|
| CPU cores | 4 | 8–16 |
| RAM | 8 GB | 16–32 GB |
| Disk (free) | 30 GB | 60 GB |
| OS | Any Linux | Debian/Ubuntu |

**Registration steps:**

1. Install GitLab Runner:
   ```bash
   curl -L https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh | sudo bash
   sudo apt-get install gitlab-runner
   ```

2. Get a runner token from the project:
   **Settings → CI/CD → Runners → New project runner**

3. Register:
   ```bash
   sudo gitlab-runner register \
     --url https://gitlab.com \
     --token <runner-token> \
     --executor docker \
     --docker-image debian:trixie \
     --description "kernel-builder" \
     --tag-list kernel-builder
   ```

4. Update `.gitlab-ci.yml` to use your tag instead of `saas-linux-xlarge-amd64`:
   ```yaml
   tags: [kernel-builder]
   ```

### Option C — Disable build CI, use upstream artifacts (current fallback)

If neither Premium nor a self-hosted runner is available, the CI jobs will
remain but simply won't run (they stay pending). Kernel packages can be
obtained directly from upstream:

- XanMod: https://xanmod.org
- Liquorix: https://liquorix.net

The tracking-fork CI (lint, upstream-check, security scan) runs on standard
shared runners and is unaffected.

## Current state

| Repo | CI jobs on shared runners | CI jobs needing large runner |
|---|---|---|
| `xan-mod-linux-kernel` | — | `7.0 x64v2`, `7.0 x64v3` |
| `xanmod-unified-kernel` | `lint`, `upstream-check` | `build:*` |

The `lint` and `upstream-check` jobs in `xanmod-unified-kernel` run on
`alpine:3.19` and work on the free plan today.

## Switching runner tags

To switch from SaaS large runners to a self-hosted runner, replace the `tags`
field in each build job:

```yaml
# Before (Premium required)
tags: [saas-linux-xlarge-amd64]

# After (self-hosted)
tags: [kernel-builder]
```


## Native RISC-V 64-bit GitHub Actions runner

The self-hosted GitHub Actions build workflow supports a manual `riscv64`
target. This path is **experimental** and requires a native 64-bit RISC-V
Linux runner; it is not a cross-compile job and it is not enabled as an
automatic pull-request check.

Configure the runner with all of these labels:

```text
self-hosted
linux
riscv64
```

The runner must report `riscv64` from `uname -m`. The workflow maps the
dispatch target `riscv64` to the Linux kernel build architecture
`ARCH=riscv`, uses `configs/base/riscv64.config`, and names uploaded
artifacts with the `riscv64` target. Do not label an x86-64 or ARM64 runner
as `riscv64`.

Use a Linux distribution with the supported package manager and install
permissions required by the workflow. As a starting point, provide at least
8 CPU cores, 16 GB RAM, and 60 GB free disk; larger builds may need more.
The workflow installs compiler and kernel packaging dependencies through the
runner's native package manager.

### Dispatching a RISC-V build

1. Register and verify a native RISC-V 64-bit runner using the labels above.
2. Open **Actions → Build (self-hosted) → Run workflow**.
3. Select the XanMod branch and set **Target architecture** to `riscv64`.
4. Leave release upload disabled for validation runs.
5. Inspect the build log and download the `xanmod-*-riscv64-packages` artifact.

A successful compile/package job is evidence of build-path viability only. It
does not establish bootability, device support, performance, or production
readiness. Those require separate testing on identified RISC-V hardware or a
qualified RISC-V virtual platform, including boot, storage, networking,
initramfs, and distribution-specific package installation checks. XanMod's
RISC-V patch/config compatibility remains experimental until those checks
are documented.


## RISC-V 64-bit cross-compilation workflow

A hosted cross-compilation path is also available and is the preferred first
CI validation route when a native RISC-V runner is not provisioned.

1. Open **Actions → Build → Run workflow**.
2. Select `debian`, `devuan`, or `ubuntu` as the target distribution.
3. Select `riscv64` as the target architecture.
4. Select the XanMod source branch and run the workflow.

The workflow installs `gcc-riscv64-linux-gnu`. The build driver maps Debian
architecture `riscv64` to kernel `ARCH=riscv` and
`CROSS_COMPILE=riscv64-linux-gnu-`. When a distro-specific
`configs/<distro>/config.riscv64` fragment is absent, it now loads the
shared `configs/base/riscv64.config` fragment before the XanMod feature
fragment.

Cross-compilation can validate configuration resolution, patch application,
compilation, and package generation. It does not validate bootability or
hardware operation. Keep RISC-V experimental until native hardware or
qualified virtual-platform boot and runtime checks have been completed.
