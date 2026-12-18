# Changelog

## [Unreleased]

## [0.0.1] - 2026-12-18

### Added
- The Dockerfile: Radicle 1.10.3 (checked against its published sha256), `radicle-ci-broker` 0.32.1, `ci-adapter` at a pinned commit, on Alpine 3.23 with git, user 65532.
- `scripts/smoke.sh`, the CI workflow (hadolint, build, Trivy, smoke test) and the signed publish workflow (quay.io and Docker Hub, keyless cosign, SBOM, provenance, mirror to the self-hosted registry).
