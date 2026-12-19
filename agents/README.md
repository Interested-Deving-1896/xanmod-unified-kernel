# XanMod agent guidance

This repository is a flavour-specific build and packaging consumer in the LKFM ecosystem. It is not the policy authority for kernel artifact qualification.

## Local review focus

Review the XanMod source revision and vanilla merge-base, patch-series ordering and digests, distro config.base/config.arch layering, XanMod fragments, architecture mapping, and package outputs. A base repository READY sentinel is only an availability hint; it is not qualification evidence.

## Shared LKFM skills

Use the LKFM skill contracts as the canonical guidance for kernel work:

- [find-fixes](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/find-fixes/SKILL.md)
- [stable-tag](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/stable-tag/SKILL.md)
- [find-siblings](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/find-siblings/SKILL.md)
- [commit-message](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/commit-message/SKILL.md)
- [writing-kunit-tests](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/writing-kunit-tests/SKILL.md)
- [kernel-content-review](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/blob/feat/kernel-agent-skills-content-governance/agents/skills/kernel-content-review/SKILL.md)

Skills are instructions, not permissions. Default to inspect/report/plan/dry-run. Human review is required for source changes, builds that consume external inputs, and all publication actions.
