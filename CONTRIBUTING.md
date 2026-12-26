# Contributing

This repository is one Dockerfile, one smoke test and two workflows. A change is a pull request that keeps these true:

- every base image stays pinned by digest, and both Radicle downloads (node and HTTP daemon) stay checked against a pinned sha256 in the same `RUN`;
- `podman build .` and `CONTAINER_ENGINE=podman bash scripts/smoke.sh <image>` pass locally, and CI (hadolint, build, Trivy, smoke test) is green;
- a new program in the image has a line in the README's table and a check in `scripts/smoke.sh`;
- comments say why, and commit messages are one short line.

Licence: 0BSD. Report security problems as described in [SECURITY.md](SECURITY.md), not in a pull request.
