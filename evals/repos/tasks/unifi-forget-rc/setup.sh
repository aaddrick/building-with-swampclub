#!/usr/bin/env bash
# Cache the extensions' test dependencies, so tests run without network.
set -e
deno cache extensions/models/*/*.ts
