#!/usr/bin/env bash
set -euo pipefail
lumo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$lumo_root"
# Called only after the separately reviewed Blueprint is approved. This script
# cannot inspect or assert account billing/quota; never use it to auto-select a
# paid fallback. The Blueprint currently remains an unapplied preparation.
lumo_commit=$(git rev-parse HEAD)
test "${RENDER_GIT_COMMIT:?Render must identify its actual checkout}" = "$lumo_commit"
python3 tools/cloud/lumo_candidate.py doctor
python3 tools/cloud/install_tools.py
.native-tools/python/bin/python tools/cloud/lumo_candidate.py pck \
  --commit "$lumo_commit" --output dist/lumo-native-candidate
