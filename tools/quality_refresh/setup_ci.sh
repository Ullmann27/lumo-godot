#!/usr/bin/env bash
set -euo pipefail
if [[ "${GITHUB_ACTIONS:-}" != true ]]; then
  echo 'This setup script installs dependencies only on the authorized Actions runner.' >&2
  exit 1
fi
packages=(xvfb libgl1-mesa-dri ffmpeg python3-pil)
if [[ "${LUMO_INSTALL_BLENDER:-0}" == 1 ]]; then
  packages+=(blender python3-numpy)
fi
test -f /etc/apt/sources.list.d/ubuntu.sources
sudo apt-get -o Dir::Etc::sourceparts=- -o Dir::Etc::sourcelist=/etc/apt/sources.list.d/ubuntu.sources -qq update
sudo apt-get -o Dir::Etc::sourceparts=- -o Dir::Etc::sourcelist=/etc/apt/sources.list.d/ubuntu.sources install -y "${packages[@]}"
mkdir -p "$RUNNER_TEMP/lumo-quality-engine"
curl --fail --location --retry 3 \
  https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_linux.x86_64.zip \
  -o "$RUNNER_TEMP/lumo-quality-engine/engine.zip"
printf '%s  %s\n' d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3 \
  "$RUNNER_TEMP/lumo-quality-engine/engine.zip" | sha256sum --check --strict
unzip -q "$RUNNER_TEMP/lumo-quality-engine/engine.zip" -d "$RUNNER_TEMP/lumo-quality-engine"
ln -s "$RUNNER_TEMP/lumo-quality-engine/Godot_v4.6.3-stable_linux.x86_64" "$RUNNER_TEMP/lumo-quality-engine/godot"
echo "$RUNNER_TEMP/lumo-quality-engine" >> "$GITHUB_PATH"
test "$("$RUNNER_TEMP/lumo-quality-engine/godot" --version)" = 4.6.3.stable.official.7d41c59c4
mkdir -p quality-proof
git rev-parse HEAD > quality-proof/SOURCE-COMMIT.txt
"$RUNNER_TEMP/lumo-quality-engine/godot" --version > quality-proof/ENGINE.txt
uname -a > quality-proof/HOST.txt
printf '%s\n' 'Desktop Linux, OpenGL Compatibility, Mesa software rendering.' \
  'Physics and image evidence only. No Android/Fold7 performance acceptance.' > quality-proof/SCOPE.txt
