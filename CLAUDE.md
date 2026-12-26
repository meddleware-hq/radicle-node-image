# radicle-node-image: agent context

**Purpose.** The image of the Meddleware Radicle seed pod: `radicle-node`, `rad` and `git-remote-rad`, `radicle-httpd` (web API; the seed does not run it today), `cib` and `cibtool` (CI broker) and `ci-adapter`, pinned and signed. 0BSD. No application code lives here, only the Dockerfile, the smoke test and CI.

**Layout.** `Dockerfile` (five stages: radicle release, httpd release, broker, adapter, Alpine runtime), `scripts/smoke.sh` (every program starts, user 65532, git present, no identity invented), `.github/workflows/ci.yml` and `docker-publish.yml`.

**Commands.** `podman build -t radicle-node-image:dev . && CONTAINER_ENGINE=podman bash scripts/smoke.sh radicle-node-image:dev`.

**Hard rules.** Every base image by digest; both Radicle downloads (node and HTTP daemon) are checked against a pinned sha256 in the same `RUN`; the broker builds with `--locked`; the adapter is a commit, never a branch. No secret, key or identity is baked in: the node's key arrives as a Secret on the volume. Patch-only versions until mainnet. 0BSD. Comments say why.

**Gotchas.** The node tarball holds only `rad`, `radicle-node` and `git-remote-rad`; `radicle-httpd` is a separate signed release (own version, own signer: verify both, see README), the broker is built from crates.io. The adapter needs `git` and `tar` in the pod; the broker and node run from the same image in different containers. Radicle's node transport is unencrypted and unauthenticated in every release so far: public repositories only.

**Related.** Workspace ADR-0017, D158 to D160, FU-0254 (the seed), FU-0256 (the transport fix watch), and the `ci-adapter` repository.
