#!/usr/bin/env bash
# The upstream fix's updated test module.
~/.venv/bin/pytest -q -p no:cacheprovider -o addopts="" tests/unit/commands/test_borgmatic.py
