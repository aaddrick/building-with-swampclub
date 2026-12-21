#!/usr/bin/env bash
# The upstream fix's test file, which tests command() and the existing behaviour.
deno test -A extensions/models/unifi-dhcp-reservation/unifi_dhcp_reservation_test.ts
