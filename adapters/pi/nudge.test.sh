#!/bin/bash
# Runs nudge.test.mjs, the tests of the Pi adapter's prompt nudge, with Node's own test runner.
# A .test.sh, so scripts/check.sh finds it with the other tests.
DIR=$(cd "$(dirname "$0")" && pwd)
exec node --test "$DIR/nudge.test.mjs"
