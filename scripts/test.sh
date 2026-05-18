#!/usr/bin/env bash
# Run unit tests with Lune. Exits non-zero on failure for CI gating.
set -euo pipefail
cd "$(dirname "$0")/../tests"
exec lune run runner
