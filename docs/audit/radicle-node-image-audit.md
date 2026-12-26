# Security Audit — `radicle-node-image`

**Classification:** Internal security review (first pass, the day the repository was created; the design is ADR-0017; the external review is informational under ADR-0009)
**Project:** radicle-node-image  (the container image for the git layer: the pinned Radicle node and `rad`, the HTTP daemon, the CI broker `cib` and the Kubernetes adapter `ci-adapter`, built from pinned inputs, scanned, signed and published to two registries)
**Project type:** Container image (a Dockerfile, a smoke test and the CI that builds, scans and publishes it; no code of its own)
**Template:** AUDIT_TEMPLATE.md (2026-11-01) + AUDIT_TEMPLATE_IMG.md (2026-10-08) + AUDIT_TEMPLATE_DOCS.md (2026-11-20) + AUDIT_TEMPLATE_CONF.md (2026-11-26).
  Not triggered: RUST, GO, TS (no source here; the adapter's own audit covers its code); AUTH, PX, DB, PRIV (the image holds no credential, forwards nothing, owns no schema and stores nothing about a person; the node's record-of-processing row comes with the deployment, FU-0254);
  IOP (nothing a person created is held in the image; the exit register has the Radicle rows); RFC (no standard is implemented here); SUI, SEAL, WAL, CF, OPS, HOST, PLATFORM (none touched).
**Deployment status:** released, 0.0.1 to 0.0.4 on quay.io and Docker Hub, signed; the Radicle seed runs from it since 2026-12-18, pinned by digest (2026-12-26).
**Review date:** 2026-12-18
**Reviewer:** Internal review
**Severity ceiling:** Medium — the image carries the program that faces the internet (the Radicle node) and the one that creates Jobs (the adapter); a tampered input would run in both. Realised ceiling at this pass: **Medium** (F1, F2), both with a recorded owner.
**Status:** first-pass baseline (2026-12-18); F1 and F2 DEFERRED to open follow-ups, F3 and F4 MITIGATED, three Positive

**Image:** base `alpine:3.25` pinned by index digest (the two download stages and the runtime); builders `rust:1-alpine` pinned by digest; amd64 only; user 65532; `ENTRYPOINT radicle-node`; ports 8776 (node) and 8080 (HTTP daemon, when started)   **Published:** yes

**Front matter (DOCS, CONF):**

| Field | Value |
| --- | --- |
| Documentation status | README, CHANGELOG, CONTRIBUTING, SECURITY, LICENSE (0BSD), CLAUDE.md, AGENTS.md present; `check-docs.mjs --report radicle-node-image` is run after every commit that adds files |
| Configuration surface | build arguments `RADICLE_VERSION`, `RADICLE_SHA256`, `HTTPD_VERSION`, `HTTPD_SHA256`, `BROKER_VERSION`, `CI_ADAPTER_REV`, `VERSION`; run-time `RAD_HOME` and `RAD_PASSPHRASE`; the node's, broker's and adapter's own settings are the deployment's ConfigMaps, not this repository's |
| Values that can carry a credential | none; the node's key passphrase is a Secret mounted by the deployment |

---

## Executive summary

A small repository that assembles four programs into one image: the Radicle releases (the node and, since 0.0.2, the HTTP daemon, each checked against a pinned sha256), `radicle-ci-broker` from crates.io (`--locked`, exact version) and `ci-adapter` from our own repository (pinned commit, `--locked`). The runtime is Alpine with `git`, running as a non-root user, with no secret baked in. CI lints the Dockerfile, builds, scans with Trivy (CRITICAL and HIGH with a fix) and runs a smoke test of the real image. The risk concentrates in two places that this repository cannot remove: the image is not byte-reproducible (the runtime layer upgrades Alpine's own packages, F1), and the node's network transport is unencrypted and unauthenticated in every Radicle release (F2, upstream).

## Threat model / trust boundaries

| Actor / authority | What it holds or proves | What it can do | What bounds it |
| --- | --- | --- | --- |
| files.radicle.dev (upstream) | the two release tarballs | supply a changed archive | the sha256 of each, pinned in the Dockerfile; the build stops on a mismatch |
| crates.io and its dependencies | `radicle-ci-broker` 0.32.1 and its lock file | publish code that runs in the broker pod | exact version, `--locked`, `cargo install` builds the published lock |
| GitHub `meddleware-hq/ci-adapter` | the adapter source | supply other code under the same name | the 40-hex commit pinned in `CI_ADAPTER_REV` |
| Docker Hub base images | Alpine and Rust bases | supply other layers | digest pins; Dependabot proposes bumps (the Docker group) |
| Alpine package mirrors | `git`, upgraded base packages | supply a package | Alpine's signed index; Trivy gate; not reproducible (F1) |
| CI (GitHub Actions) | publish secrets, the cosign keyless identity | push an image under our name | per-repo secrets; keyless signature bound to the workflow identity; admission checks it (ADR-0017 D160) |
| The internet peers of the node | nothing | send Radicle protocol traffic to the node | Radicle's own checks; selective seeding in the deployment; F2 |

Primary trust anchor: the digest of the published image, signed by the workflow identity and pinned by consensus in `config/images.yaml`.

## Severity scale

Critical / High / Medium / Low / Info / Positive, as in `AUDIT_TEMPLATE.md`.

## Scope

In scope: `Dockerfile`, `scripts/smoke.sh`, `.github/workflows/ci.yml` and `docker-publish.yml`, `.github/dependabot.yml`, `.dockerignore`, the documents. Out of scope: the upstream programs' code (Radicle, the broker), the adapter's code (its own audit), the deployment (audited with the platform). Commands used: `podman build`, `scripts/smoke.sh`, hadolint and Trivy through CI.

## Findings

### F1 — The runtime layer upgrades Alpine's packages, so the build is not byte-reproducible
**Severity:** Low   **Disposition:** DEFERRED (FU-0255)
**Where:** `Dockerfile`, the runtime `RUN apk upgrade --no-cache && apk add --no-cache git`
**Issue:** the pinned base is cut at one date and Alpine has published fixed revisions of busybox, musl and ssl since; without `apk upgrade` Trivy reports 13 fixable HIGH findings and the scan gate fails. With it, two builds on different days differ.
**Impact:** this image cannot be a consensus candidate (two independent builders producing the same digest, D160) until the base is bumped often enough that the upgrade is empty, or the packages are pinned by revision.
**Remediation / evidence:** the Dockerfile comment states the trade-off; FU-0255 holds the consensus work. The scan stays the gate meanwhile.

### F2 — The Radicle node's transport is unencrypted and unauthenticated
**Severity:** Medium   **Disposition:** DEFERRED (FU-0256)
**Where:** the `radicle-node` binary (upstream release 1.10.3), port 8776
**Issue:** disclosed 2026-09-23, affects every release, no fix. Code and identities cannot be forged (objects are signed); traffic can be read and withheld.
**Impact:** only public repositories may use the node (D158); an on-path attacker can delay or withhold refs.
**Remediation / evidence:** the image takes the next fixed release by bumping `RADICLE_VERSION` and `RADICLE_SHA256` together; FU-0256 watches for it.

### F3 — The adapter is built from a git commit, not from a registry release
**Severity:** Low   **Disposition:** MITIGATED
**Where:** `Dockerfile`, the `adapter` stage
**Issue:** `cargo install --git … --rev <commit> --locked` fetches the source over the network at build time.
**Impact:** a rewritten repository could serve other code under the name.
**Remediation / evidence:** the revision is a full 40-hex commit (a hash of the content, which a rewrite cannot reuse), the lock file is honoured and the repository is ours. Releasing the adapter as a crate or image would remove the stage (not planned).

### F4 — One image serves the internet-facing pod and the pod that holds a Kubernetes token
**Severity:** Info   **Disposition:** MITIGATED
**Where:** the deployment (the node pod and the broker pod use this image)
**Issue:** the node pod contains the `ci-adapter` and `cib` binaries it never runs.
**Impact:** a code-execution flaw in the node would find them, but not a token: the node's ServiceAccount has none and its NetworkPolicy blocks the API server.
**Remediation / evidence:** the manifests test asserts no token in the node pod and no ingress to the broker pod; splitting the image is not worth a second supply chain.

### F5 — Positive: every input is pinned and one is verified by hash
The tarball sum is checked with `sha256sum -c` from a file; crates are `--locked`; bases are digest-pinned; the runtime strips binaries and copies only `rad`, `radicle-node`, `git-remote-rad`, `radicle-httpd`, `cib`, `cibtool` and `ci-adapter`.

### F6 — Positive: the image is exercised, not only built
`scripts/smoke.sh` runs against the built image: `radicle-node`, `rad`, `radicle-httpd`, `cib` and `cibtool` print a version, `git-remote-rad` and `ci-adapter` are installed, the user is 65532, `git` is present, `RAD_HOME` is writable, and the node refuses to start without an identity. CI runs it on every push. That the node starts and listens with the deployment's configuration, and that `cib` accepts the broker's configuration, was checked by hand against the built image on 2026-12-18 and is a check of the deployment, not of this repository.

### F7 — Positive: publish follows the fleet's pattern
`docker-publish.yml` builds amd64, pushes to quay.io and Docker Hub, signs keylessly with cosign, and attaches an SBOM and provenance; a tag that is not `v*` publishes nothing.

---

## Section A — Invariant verification matrix

| # | Invariant | Enforced / asserted at | Proven by | Status |
| --- | --- | --- | --- | --- |
| I1 | Each Radicle tarball (node, HTTP daemon) equals its pinned sum | `Dockerfile` `sha256sum -c` | build fails on a mismatch | HOLDS |
| I2 | Every base image is pinned by digest | `Dockerfile` `FROM` lines; Dependabot | hadolint DL3007 clean; review | HOLDS |
| I3 | The process runs as non-root | `USER 65532:65532` | smoke check | HOLDS |
| I4 | No secret or token is in the image | the only `COPY` of local files is `LICENSE`; `.dockerignore` | review of the Dockerfile; no identity is invented (smoke) | HOLDS |
| I5 | The image has no fixable CRITICAL or HIGH finding | CI Trivy gate | `ci.yml` | HOLDS (depends on `apk upgrade`: F1) |
| I6 | The same inputs give the same digest | none | none | GAP (F1, FU-0255) |
| I7 | The node starts and listens with the deployment's configuration | none in this repository | the live seed since 2026-12-18; by hand 2026-12-26: the published 0.0.4 creates an identity, listens on 8776 with a read-only root and no capability, and keeps its node id when the container is replaced | HOLDS (live and by hand; no automated test here) |

## Section B — Supply-chain, publish-authority & capability matrix

### B.1 Dependency & CVE risk

| Dependency | Pin | Update path | Risk |
| --- | --- | --- | --- |
| Radicle release | version and sha256 | manual bump, both together; FU-0256 watches | transport flaw (F2) |
| `radicle-httpd` release | version and sha256; its signature is checked at pin time | manual, both together, only when signed by the key its page lists | read-only web API; not started by the deployment today |
| `radicle-ci-broker` | exact version, `--locked` | manual | its dependency tree is audited by `cargo install --locked` only; no `cargo deny` here |
| `ci-adapter` | commit | manual after the adapter's release | F3 |
| Alpine, Rust base | digest | Dependabot Docker group | F1 |
| GitHub Actions | full commit SHA | Dependabot | as the fleet |
| hadolint (CI only) | version and digest | manual | none in the image |

### B.2 Publish authority, capabilities & secret custody

The publish secrets (`QUAY_USERNAME`, `QUAY_TOKEN`, `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`) are set by the maintainer (four releases have used them). The cosign signature is keyless. No private key lives in the repository.

## Section C — Test-coverage & hermetic/live split

Coverage grade B−: the build, the lint, the scan and a smoke test of the programs run in CI; the node's start-up with the deployment's configuration is not automated. Live-only: the node reaching real peers, the broker running a job (the adapter's rehearsal and the pilot on the rebuilt node, FU-0254), and the hostPort under Cilium.

## Section D — Deployment-readiness gates

### pre-localnet
- [x] Dockerfile pinned, linted, built, scanned and smoke-tested in CI
### pre-testnet (the pilot on the rebuilt node)
- [x] Cut `v0.0.1`, publish, pin by digest consensus — 2026-12-18; 0.0.4 is the pinned release (2026-12-26)
- [ ] Reproducibility decision for the consensus lane (FU-0255)
### pre-mainnet
- [ ] A Radicle release that fixes the transport (FU-0256)

## Cross-project themes

Supply chain: exact pins everywhere except the Alpine package revisions (F1). Chain-access layering: not applicable (no chain access). Secrets: none in the image; the passphrase is the deployment's. Observability: the node and broker log to standard error, collected like any pod.

## Normative requirements (MUST / MUST NOT)

1. The image MUST run as a non-root user and MUST NOT contain a secret, a token or a private key. (Holds.)
2. Every download MUST be checked against a pinned hash and every base MUST be pinned by digest. (Holds.)
3. The image MUST NOT be released while the scan reports a fixable CRITICAL or HIGH finding. (Holds: CI gate.)
4. Only public repositories MUST use the node built from this image while the transport flaw stands. (Deployment rule, D158; holds by configuration.)

## Implementation suggestions (SHOULD / MAY)

- SHOULD add a `cargo deny` or advisory check of the broker's lock file at build time.
- MAY pin the Alpine package revisions to make the build reproducible (FU-0255).
- MAY split the node and broker images if the node ever needs a smaller surface.

## Open questions (`OQ#`)

- OQ1: Is the image a consensus candidate (D160), or does the git layer stay on single-source images until Radicle has a fixed transport? (FU-0255)

## Risks (residual)

An unfixed upstream transport (F2); a compromised upstream release is caught only by the pinned sum and the scan; the not-reproducible runtime layer (F1).

## Re-verification log

| Date | What | Result |
| --- | --- | --- |
| 2026-12-18 | First pass; podman build and smoke pass locally; the CI lint and scan findings (DL4006, busybox fixes) were fixed in the same pass | baseline |
| 2026-12-26 | Record check while reading every file (no new pass): statements left from the day the repository was created corrected (released and running, base 3.25, the HTTP daemon and `cibtool`, actions by SHA); hadolint was pinned by tag although the workflow said by digest, now both; hadolint 2.17.0 and the smoke test (11 of 11, on the published 0.0.4) pass | I7 HOLDS; F1 and F2 unchanged |
