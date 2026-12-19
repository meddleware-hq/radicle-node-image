# radicle-node-image

The container image of the Meddleware Radicle seed: `radicle-node` and `rad` from the pinned upstream release, the CI broker `cib`, and `ci-adapter`
(the adapter that turns a trigger into a hardened Kubernetes Job). It is built for one pod, `source/radicle` on the node (workspace ADR-0017).

| Program | From | Pin |
| --- | --- | --- |
| `radicle-node`, `rad`, `git-remote-rad` | the upstream release tarball (musl, static) | `RADICLE_VERSION` and `RADICLE_SHA256` in the Dockerfile; the build stops if the download differs |
| `cib` | `radicle-ci-broker` on crates.io | `BROKER_VERSION`, built with `--locked` |
| `ci-adapter` | [meddleware-org/ci-adapter](https://github.com/meddleware-org/ci-adapter), feature `cluster` | `CI_ADAPTER_REV`, a commit |
| `git` | Alpine 3.23 | the pinned base image's package index |

It is amd64 only. The runtime is Alpine (not distroless) because the node and the adapter run `git`. The user is 65532; `RAD_HOME` is `/var/lib/radicle`
and is the volume the StatefulSet mounts. The default command is `radicle-node`; the broker is started in its own container of the same pod with `cib`.

```bash
podman build --tag radicle-node-image:dev .
CONTAINER_ENGINE=podman bash scripts/smoke.sh radicle-node-image:dev
```

Published images (`quay.io/meddleware-org/radicle-node-image`, also on Docker Hub) are signed keyless with cosign by this repository's `docker-publish.yml` on a
`v*` tag, with a build-provenance attestation and an SBOM:

```bash
cosign verify --certificate-identity-regexp '^https://github.com/meddleware-org/radicle-node-image/\.github/workflows/docker-publish\.yml@refs/tags/v' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com quay.io/meddleware-org/radicle-node-image@<digest>
```

## Moving a pin

- **Radicle (node):** take the new version and the sha256 published beside the tarball (`files.radicle.dev/releases/<version>/`), change both ARGs together, build, run the smoke test.
  Upstream has no release that fixes the unencrypted node transport yet (workspace FU-0256); the seed carries public repositories only.
- **Broker:** change `BROKER_VERSION`. **Adapter:** change `CI_ADAPTER_REV` to a commit whose CI is green.
- **Base images:** Dependabot moves the digests; merge when CI is green.

## The HTTP daemon

`radicle-httpd` (the read-only web API and HTTPS clone endpoint) has its own release page and its own signer. The pinned version is the newest one whose detached signature verifies against the key the
download page lists for it (`ssh-keygen -Y check-novalidate -n file -s <archive>.sig < <archive>`, key `SHA256:s/6EWLSAoeZWREZxj8vr6FtM6NaDjWhwsGB80eoaSzs`) and whose sha256 equals the published one. To bump `HTTPD_VERSION`
and `HTTPD_SHA256`, do both checks again; a release signed by a key the page does not list waits. It serves JSON only: a browsable interface is a separate program (the Radicle explorer) and is not in this image.

Licence: 0BSD for this repository; the bundled programs keep their own licences (Radicle and the broker: MIT or Apache-2.0). How to propose a change: [CONTRIBUTING.md](CONTRIBUTING.md).
