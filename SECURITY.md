# Security Policy

## Scope

This policy covers the container image build (`Dockerfile`, the workflows) and the published images `quay.io/meddleware-org/radicle-node-image` and `docker.io/meddleware/radicle-node-image`: a base-image or pin problem, a download that is not verified, a secret or key in an image layer, a program running as root.

It does not cover Radicle itself (report to [radicle.dev](https://radicle.dev)), the CI broker (its own project) or `ci-adapter` (its own repository and policy).

Report privately through GitHub's security advisories for this repository.

## Security model (invariants)

1. **Every input is pinned.** Base images by digest, the Radicle release by version and sha256, the broker by version with `--locked`, the adapter by commit.
2. **No secret or identity is in the image.** The node's key and passphrase arrive as a Secret on the volume at run time.
3. **Non-root.** The image runs as 65532 and needs no capability.
4. **Signed.** Each release is signed keyless with cosign, from this repository's `docker-publish.yml` on a `v*` tag, with provenance and an SBOM.

## Known upstream limit

Radicle's node transport is unencrypted and unauthenticated in every release so far (disclosed 2026-09-23). The seed carries public repositories only; release integrity never depends on this transport (workspace ADR-0017).

## Supported versions

Only the latest published image tag receives security fixes.

## Reporting a vulnerability

Use the repository's private security advisory form. Expect a first answer within a week.
