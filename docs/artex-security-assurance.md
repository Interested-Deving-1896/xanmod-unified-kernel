# ARTEX security-assurance integration

XanMod remains a flavour-specific source, patch, configuration, build, and
packaging consumer. ARTEX is an optional, out-of-process security-assessment
provider, not a kernel source resolver or build/qualification authority.

## Intended use

ARTEX may assess explicitly authorized services around XanMod development and
distribution: build/control APIs, artifact/package registries, update endpoints,
signing/metadata services, and isolated lab interfaces. Kernel source and binary
correctness remain established through LKFM provenance/qualification and
kernel-native validation (KUnit, kselftest, syzkaller, static analysis, and
architecture-specific runtime tests).

## Required evidence binding

A future LKFM hand-off must bind the exact XanMod upstream branch and immutable
source commit, matching vanilla base/tag and merge-base, patch-series and
config digests, architecture, toolchain/build identity, artifact SHA-256,
target profile, ARTEX immutable version/commit, assessment/task ID, authorized
target allow-list digest, operator approval, timestamps, coverage, findings,
evidence digests, and retest lineage.

ARTEX completion status is not a kernel build pass. Missing, stale, partial,
unverifiable, or mismatched evidence is indeterminate; confirmed policy failures
are blocked. LKFM alone decides qualification.

## LKFM envelope contract

The shared transport contract is version 1.0.0 and is being introduced in
[LKFM PR #30](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/pull/30)
at `schemas/lkfm/artex-assessment-envelope.schema.json`. The XanMod adapter
must additionally bind the resolved upstream branch, immutable source commit,
vanilla base/tag, merge-base, patch/config digests, and target architecture.
Transport eligibility is not a kernel qualification result.

## Safety and license

Default to offline inventory, evidence validation, and dry-run planning. Any
live assessment requires written target-specific authorization, a per-task
allow-list, deny rules, bounded budgets, and human approval. Review scanner
output before ingestion; scanner-supplied scope metadata is not independent
authorization. Do not scan upstream, third-party, or production services
without written permission.

Keep ARTEX out-of-process and preserve its AGPL-3.0 boundary. No secrets,
signing keys, or unredacted traffic enter this repository. No kernel install,
module load, boot change, release, or mirror propagation is authorized.

## Offline ARTEX export hand-off

The current ARTEX source provides an authenticated JSON findings export at
`GET /api/exploration/findings/export?scope=all&format=json`; a separate
`GET /api/traffic/export/har` produces supplementary HAR traffic, not a
complete security-assessment envelope. An operator can download the findings
JSON from an authorized ARTEX instance and pass it to the offline importer in
[LKFM PR #30](https://github.com/Interested-Deving-1896/Linux-Kernel-Framework-Manager/pull/30):
`tools/artex_contract/import_findings.py`.

The importer accepts a reviewed LKFM context envelope and a local JSON export;
it makes no ARTEX API calls and performs no scans. It intentionally sets
authentication to unverified, coverage to incomplete, and policy classification
to unknown because the export alone does not prove those facts. The resulting
transport disposition is therefore indeterminate until independent
authentication and complete scope/coverage/evidence verification are supplied.
No raw finding narrative, credentials, signing keys, or unredacted traffic are
copied into the kernel repository. ARTEX status is never a kernel qualification.
