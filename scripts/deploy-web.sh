#!/usr/bin/env bash
# Local Web export helper for Survivor Arena (Godot 4.7)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
exec python3 "$ROOT/tools/build_web.py"
