#!/usr/bin/env bash
# Runs the Antigravity plugin/adapter unit and integration tests.
set -Eeuo pipefail
shopt -s inherit_errexit
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
node --test "$here/antigravity.test.mjs"
