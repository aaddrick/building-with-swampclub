#!/usr/bin/env bash
# The upstream fix's new test, plus the rest of the HTTP prober tests.
go test -count=1 -run 'TestHTTPBodyFile|TestHTTP' ./prober
