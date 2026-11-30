#!/bin/bash
# Runs imports.test.mjs, the tests of the Pi adapter's `@path` imports, with Node's own test runner.
# A .test.sh, so scripts/check.sh finds it with the other tests.
DIR=$(cd "$(dirname "$0")" && pwd)
exec node --test "$DIR/imports.test.mjs"
