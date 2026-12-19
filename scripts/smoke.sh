#!/usr/bin/env bash
# smoke.sh: run each program of the image once and check the facts the deployment relies on.
#
#   bash scripts/smoke.sh <image>      (CONTAINER_ENGINE=podman for rootless podman)
#
# Checks: radicle-node, rad, radicle-httpd, git-remote-rad, cib, cibtool and ci-adapter exist and start; the user is 65532, not root; git is present for the node and the adapter;
# RAD_HOME is the volume path and is writable by that user; the node refuses to start without an identity (it must not create one by itself).
set -euo pipefail

image=${1:?usage: smoke.sh <image>}
engine=${CONTAINER_ENGINE:-docker}
pass=0
fail=0
# ok <message>: count and print a passing check.
ok() { pass=$((pass + 1)); echo "  ok   $*"; }
# bad <message>: count and print a failing check.
bad() { fail=$((fail + 1)); echo "  FAIL $*"; }
# run <program and arguments>: the image's own tools, with no entrypoint, as the image's user.
run() { "${engine}" run --rm --entrypoint "$1" "${image}" "${@:2}"; }

for prog in radicle-node rad radicle-httpd cib cibtool; do
  if run "${prog}" --version >/dev/null 2>&1; then ok "${prog} --version"; else bad "${prog} --version"; fi
done
# git-remote-rad and ci-adapter print no version: it is enough that the files are there and executable.
for prog in git-remote-rad ci-adapter; do
  if "${engine}" run --rm --entrypoint /bin/sh "${image}" -c "test -x /usr/local/bin/${prog}"; then ok "${prog} is installed"; else bad "${prog} is missing"; fi
done
if [[ "$(run /usr/bin/id -u)" == 65532 ]]; then ok "runs as 65532"; else bad "does not run as 65532"; fi
if run /usr/bin/git --version >/dev/null 2>&1; then ok "git is present"; else bad "git is missing"; fi
if run /bin/sh -c 'test -w "$RAD_HOME" && echo "$RAD_HOME"' | grep -q '^/var/lib/radicle$'; then ok "RAD_HOME is writable"; else bad "RAD_HOME is not writable"; fi
# Without an identity the node must stop with an error, never invent one.
if run radicle-node >/dev/null 2>&1; then bad "the node started without an identity"; else ok "the node refuses to start without an identity"; fi

echo "${pass} passed, ${fail} failed"
[[ "${fail}" -eq 0 ]]
