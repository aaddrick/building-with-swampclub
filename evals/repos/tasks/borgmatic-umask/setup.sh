#!/usr/bin/env bash
# A virtualenv with borgmatic's pinned test dependencies, outside the repo.
set -e
python3 -m venv ~/.venv
~/.venv/bin/pip install -q -r test_requirements.txt
~/.venv/bin/pip install -q --no-deps -e .
