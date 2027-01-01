#!/bin/sh
# Kept for habit: the checks live in tools/check.py.
exec "$(dirname "$0")/check.py" "$@"
