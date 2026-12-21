#!/usr/bin/env bash
# Module downloads and a warm build cache, so tests run without network.
set -e
go mod download
go test -count=1 -run XXX_none ./prober >/dev/null
