#!/bin/bash
# Runs budget.test.mjs, the tests of the Pi adapter's context budget, with Node's own test runner.
# A .test.sh, so scripts/check.sh finds it with the other tests.
DIR=$(cd "$(dirname "$0")" && pwd)
exec node --test "$DIR/budget.test.mjs"
