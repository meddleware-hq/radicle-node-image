# radicle-node-image

The container image of the Meddleware Radicle seed: `radicle-node` and `rad` from the pinned upstream release, the web API `radicle-httpd`, the CI broker `cib`
and `ci-adapter` (the adapter that turns a trigger into a hardened Kubernetes Job). It is built for one pod, `source/radicle` on the node (workspace ADR-0017).

| Program | From | Pin |
| --- | --- | --- |
| `radicle-node`, `rad`, `git-remote-rad` | the upstream release tarball (musl, static) | `RADICLE_VERSION` and `RADICLE_SHA256` in the Dockerfile; the build stops if the download differs |
| `radicle-httpd` | its own upstream release tarball (musl, static) | `HTTPD_VERSION` and `HTTPD_SHA256`, checked the same way ([below](#the-http-daemon)) |
| `cib`, `cibtool` (the broker and its operator tool) | `radicle-ci-broker` on crates.io | `BROKER_VERSION`, built with `--locked` |
| `ci-adapter` | [meddleware-hq/ci-adapter](https://github.com/meddleware-hq/ci-adapter), feature `cluster` | `CI_ADAPTER_REV`, a commit |
| `git` | Alpine | the package index of the base image pinned in the Dockerfile |

It is amd64 only. The runtime is Alpine (not distroless) because the node and the adapter run `git`. The user is 65532; `RAD_HOME` is `/var/lib/radicle`
and is the volume the StatefulSet mounts. The default command is `radicle-node`; the broker is started in its own container of the same pod with `cib`.

## Build

```bash
podman build --tag radicle-node-image:dev .
CONTAINER_ENGINE=podman bash scripts/smoke.sh radicle-node-image:dev
```

The build compiles the broker and the adapter from source, so the first one is slow.

Published images (`quay.io/meddleware/radicle-node-image`, also on Docker Hub) are signed keyless with cosign by this repository's `docker-publish.yml` on a
`v*` tag, with a build-provenance attestation and an SBOM:

```bash
cosign verify --certificate-identity-regexp '^https://github.com/meddleware-hq/radicle-node-image/\.github/workflows/docker-publish\.yml@refs/tags/v' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com quay.io/meddleware/radicle-node-image@<digest>
```

## Configure

The node reads two variables; everything else is a file or an argument of the program that is started.

| Setting | What it is |
| --- | --- |
| `RAD_HOME` | Where the node keeps its key, configuration and repositories. `/var/lib/radicle` in the image: mount a volume there |
| `RAD_PASSPHRASE` | The passphrase that seals the node's key. Needed when the key is created and at every start |
| `$RAD_HOME/config.json` | Radicle's own settings, written with defaults when the identity is created. The default seeds nothing (`seedingPolicy.default` is `block`) |
| `--listen <address>:<port>` | The node accepts connections only when it is told where to listen, here or in `config.json` |

## Run

The node refuses to start without an identity, so create one on the volume first. Set `RAD_PASSPHRASE` in the environment beforehand; `<image>` is the published
image with its digest.

```bash
podman volume create radicle-data
podman run --rm -v radicle-data:/var/lib/radicle -e RAD_PASSPHRASE --entrypoint rad <image> auth --alias my-seed
podman run -d --name radicle --read-only --tmpfs /tmp --cap-drop ALL -v radicle-data:/var/lib/radicle -e RAD_PASSPHRASE \
  -p 8776:8776 <image> --listen 0.0.0.0:8776
podman exec radicle rad node status
```

The other programs are started from the same image with another entrypoint: `--entrypoint radicle-httpd <image> --listen 0.0.0.0:8080` for the web API (it only reads, so its
volume can be mounted `:ro`), and `--entrypoint cib` for the broker, which needs its own configuration file and a Kubernetes API to be useful.

## Upgrade and back up

- **Upgrade:** stop the container (`podman stop` lets the node remove its control socket; a node that was killed leaves `$RAD_HOME/node/control.sock` behind and the next one refuses to start until
  the file is removed), then start the new image on the same volume. The node keeps its identity.
- **Back up:** `keys/` and `config.json` from the volume, and the passphrase, which opens nothing without the key file. Losing the key means a new node identity. The repositories in
  `storage/` are copies of what other nodes hold and can be seeded again.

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
