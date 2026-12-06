#!/bin/sh
# Validate character recipes against the character/v1 schema (stdlib validator, jsonschema cross-check if installed).
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
exec python3 -I "$ROOT/tools/chars/schema_validate.py" "$ROOT/game/data/characters/character.schema.json" "$@"
