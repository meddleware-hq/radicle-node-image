# Changelog

## [Unreleased]

### Added

- README: how to configure, run, upgrade and back up a node from this image, each command run against the published 0.0.4; `radicle-httpd` and `cibtool` in the table of programs.

### Changed

- Base image: Alpine 3.25 (from 3.23).
- CI: hadolint 2.17.0, pinned by digest (it was a version tag only). The SBOM steps of the release fall back to the default namespaces like the other steps.
- CI: the green-CI read is pinned to the web-foundation commit that refuses a tag on a commit that is not on main, even when the CI fallback would pass (workspace FU-0361).
- CI: a release reads the green CI result instead of running CI again; the private-registry mirror job is removed (the private registry is filled on the node).

## [0.0.4] - 2026-12-19

### Changed

- Published from the GitHub organisation `meddleware-hq`: the repository moved, so the release signature, provenance and registry namespace follow. No code change.

## [0.0.3] - 2026-12-19

### Changed
- `ci-adapter` at `209fc20` (0.0.6): the new `job_runtime_class` setting, which the live seed uses to run delegates' jobs under `runc` (the node's default `crun` refuses a process the signal to its own child).

## [0.0.2] - 2026-12-19

### Added
- `radicle-httpd` 0.30.0 (sha256 checked in the build; signature verified at pin time against the key the download page lists), smoke-tested; port 8080 exposed.
- `cibtool`, the broker's operator tool: `cibtool trigger --patch <id>` re-runs CI for a patch after a delegate approved it (a label change raises no event).

## [0.0.1] - 2026-12-18

### Added
- The Dockerfile: Radicle 1.10.3 (checked against its published sha256), `radicle-ci-broker` 0.32.1, `ci-adapter` at a pinned commit, on Alpine 3.23 with git, user 65532.
- `scripts/smoke.sh`, the CI workflow (hadolint, build, Trivy, smoke test) and the signed publish workflow (quay.io and Docker Hub, keyless cosign, SBOM, provenance, mirror to the self-hosted registry).
