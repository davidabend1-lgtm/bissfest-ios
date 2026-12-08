#!/bin/bash
# Baut das Essens-Erkennungsmodell in den angegebenen Ordner (FoodCLIP.mlpackage + food_labels.json).
# Läuft in den Bau-Workflows vor xcodegen. Lokal: bash tools/foodmodel/build.sh App/Resources/FoodModel
set -euo pipefail
OUT="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"

if ! command -v uv >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    brew install -q uv
  else
    python3 -m pip install -q --user uv
    export PATH="$HOME/.local/bin:$PATH"
  fi
fi

# Eigenes Python 3.11: dazu passen die festgelegten Versionen von PyTorch und coremltools.
VENV="${RUNNER_TEMP:-/tmp}/foodmodel-venv"
uv venv -q -p 3.11 "$VENV"
# shellcheck disable=SC1091
source "$VENV/bin/activate"
if [ "$(uname)" = "Linux" ]; then
  # PyTorch ohne Grafikkarten-Teile (viel kleiner).
  uv pip install -q --index-url https://download.pytorch.org/whl/cpu torch==2.5.1 torchvision==0.20.1
fi
uv pip install -q -r "$HERE/requirements.txt"
python "$HERE/build_model.py" "$ROOT/Packages/VyoraCore/Sources/VyoraCore/FoodCatalog.swift" "$OUT"
du -sh "$OUT"/*
