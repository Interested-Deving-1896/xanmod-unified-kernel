# xanmod-unified-kernel

[![AI agent ready](https://img.shields.io/badge/AI_agent-ready-2ea44f?style=flat-square)](https://github.com/Interested-Deving-1896/fork-sync-all/blob/main/DOCS/ai-agent-badges.md)
[![Open in Codex](https://img.shields.io/badge/Open_in-Codex-000000?style=flat-square&logo=openai&logoColor=white)](https://openai.com/codex/)
[![Open in Claude Code](https://img.shields.io/badge/Open_in-Claude_Code-d97757?style=flat-square&logo=anthropic&logoColor=white)](https://claude.ai/code)
[![Open in GitHub Copilot](https://img.shields.io/badge/Open_in-GitHub_Copilot-181717?style=flat-square&logo=githubcopilot&logoColor=white)](https://github.com/copilot)
[![Open in Cursor](https://img.shields.io/badge/Open_in-Cursor-111111?style=flat-square)](https://cursor.com/)
[![Use with Gemini CLI](https://img.shields.io/badge/Use_with-Gemini_CLI-4285f4?style=flat-square&logo=googlegemini&logoColor=white)](https://github.com/google-gemini/gemini-cli)
[![KDE Eco](https://img.shields.io/badge/KDE%20Eco-certified-brightgreen?logo=kde&logoColor=white&style=flat-square)](https://eco.kde.org/) [![Blue Angel](https://img.shields.io/badge/Blue%20Angel-DE--UZ%20215-0055a4?style=flat-square)](https://www.blauer-engel.de/en/certification/criteria)











<!-- AI:start:what-it-does -->
This project provides a build system for creating XanMod Linux kernel packages in a distribution-agnostic and architecture-agnostic manner. It automates the process of building `.deb` packages for multiple Linux distributions and architectures, streamlining kernel deployment for developers and system integrators. It supports various workflows, including building OCI images and publishing releases.
<!-- AI:end:what-it-does -->

## Architecture

<!-- AI:start:architecture -->
The project consists of a build system for creating XanMod Linux kernel `.deb` packages across multiple distributions and architectures. It uses a `Makefile` to define build targets, default configurations, and tiered architecture support. The build process fetches the XanMod kernel source from a Git repository, applies patches, and produces distribution-specific packages. The directory structure organizes build artifacts, patches, and configuration files.

Key components:
- `Makefile`: Central build logic, including targets for building, releasing, and dependency management.
- `build.sh`: Helper script for build automation.
- `patches/`: Contains kernel patches applied during the build process.
- `configs/`: Stores kernel configuration files for different architectures and distributions.
- `output/`: Directory where built `.deb` packages are stored.
- `.github/workflows/`: Contains CI/CD workflows for automated builds and repository maintenance.

Directory structure:
```plaintext
.
├── Makefile
├── build.sh
├── patches/
├── configs/
├── output/
├── .github/
│   └── workflows/
├── docs/
└── LICENSE
```
<!-- AI:end:architecture -->

## Install

<!-- Add installation instructions here. This section is yours — the AI will not modify it. -->

```bash
git clone https://github.com/Interested-Deving-1896/xanmod-unified-kernel.git
cd xanmod-unified-kernel
```

## Usage

<!-- Add usage examples here. This section is yours — the AI will not modify it. -->

## Configuration


Config fragments are layered in order:
1. `configs/{distro}/config.base`
2. `configs/{distro}/config.{arch}`
3. `configs/xanmod-fragments/config.xanmod`

See [AGENTS.md](AGENTS.md) for full build system documentation.

## CI

<!-- AI:start:ci -->
The repository uses GitHub Actions for continuous integration. Below are the relevant workflows:

- **build.yml**: Builds XanMod kernel `.deb` packages for specified distributions and architectures. No secrets required.
- **release.yml**: Publishes built packages as GitHub Releases. Requires `GH_TOKEN` for authentication.
- **lint.yml**: Runs shell linting checks on scripts and configurations. No secrets required.
- **mirror-artifacts.yml**: Mirrors build artifacts to external storage. Requires `STORAGE_KEY` and `STORAGE_SECRET`.
- **cleanup-pollution.yml**: Cleans up temporary files and directories post-build. No secrets required.
- **check-gitlab-sync.yml**: Verifies synchronization status with the upstream GitLab repository. Requires `GITLAB_TOKEN`.
- **rotate-token.yml**: Rotates API tokens for external integrations. Requires `ADMIN_TOKEN`.

Secrets must be configured in the repository settings for workflows requiring authentication.
<!-- AI:end:ci -->

## TUXEDO hardware support

Optional TUXEDO driver and vendor-kernel integration is documented in [TUXEDO hardware support](docs/tuxedo-hardware-support.md). The GitHub source repositories are read-only mirrors; see that document for upstream contribution destinations and compatibility safeguards.

## Mirror chain

<!-- AI:start:mirror-chain -->
This repo is maintained in [`Interested-Deving-1896/xanmod-unified-kernel`](https://github.com/Interested-Deving-1896/xanmod-unified-kernel) and mirrored through:

```
Interested-Deving-1896/xanmod-unified-kernel  ──►  OpenOS-Project-OSP/xanmod-unified-kernel  ──►  OpenOS-Project-Ecosystem-OOC/xanmod-unified-kernel
```

Changes flow downstream automatically via the hourly mirror chain in
[`fork-sync-all`](https://github.com/Interested-Deving-1896/fork-sync-all).
Direct commits to OSP or OOC are detected and opened as PRs back to `Interested-Deving-1896`.
<!-- AI:end:mirror-chain -->

## Contributors

<!-- AI:start:contributors -->
| Contributor | Commits |
|---|---|
| [@Interested-Deving-1896](https://github.com/Interested-Deving-1896) | 478 |
| [@web-flow](https://github.com/web-flow) | 1 |
<!-- AI:end:contributors -->

## Origins

<!-- AI:start:origins -->
_Original project — no upstream influences recorded._
<!-- AI:end:origins -->

## Resources

<!-- AI:start:resources -->
_No additional resource files found._
<!-- AI:end:resources -->

## Accessibility

<!-- AI:start:accessibility -->
No `accessibility-report.json` was found when this README was generated. Check the
[Actions tab](https://github.com/Interested-Deving-1896/xanmod-unified-kernel/actions) for repository-specific checks, and document an
accessibility status only when a report or workflow provides evidence for it.




See the [W3C Web Content Accessibility Guidelines (WCAG)](https://www.w3.org/WAI/standards-guidelines/wcag/)
for accessibility guidance.
<!-- AI:end:accessibility -->

## License

<!-- AI:start:license -->
[MIT](https://github.com/Interested-Deving-1896/xanmod-unified-kernel/blob/main/LICENSE) © 2026 [Interested-Deving-1896](https://github.com/Interested-Deving-1896)
<!-- AI:end:license -->


## Framework hardware support

Framework Computer hardware source provenance, model-specific compatibility requirements and safe integration boundaries are documented in [Framework hardware support](docs/framework-hardware-support.md). This is an integration contract, not a claim of tested hardware support.
