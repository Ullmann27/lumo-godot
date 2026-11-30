#!/usr/bin/env bash
set -euo pipefail

native_checkout="${CI_PROJECT_DIR:-${GITHUB_WORKSPACE:-}}"
: "${native_checkout:?An actual CI checkout directory is required}"
test "$(uname -m)" = x86_64
native_privilege=()
if test "$(id -u)" -ne 0; then native_privilege=(sudo); fi
export DEBIAN_FRONTEND=noninteractive
"${native_privilege[@]}" apt-get -o Acquire::Retries=3 update -qq
"${native_privilege[@]}" apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
  ca-certificates curl git unzip zip file xz-utils sudo \
  python3 python3-venv python3-pip python3-pil \
  xvfb xauth mesa-utils mesa-vulkan-drivers libgl1-mesa-dri libgl1 libegl1 \
  libx11-6 libxcursor1 libxinerama1 libxrandr2 libxi6 libasound2t64 \
  libfontconfig1 libvulkan1 fonts-dejavu-core ffmpeg
if test "${LUMO_INSTALL_BLENDER:-0}" = 1; then
  "${native_privilege[@]}" apt-get -o Acquire::Retries=3 install -y --no-install-recommends blender python3-numpy
fi

native_tools="$native_checkout/.native-tools"
native_cache="$native_checkout/.native-cache/godot-4.6.3"
mkdir -p "$native_tools/bin" "$native_cache" "$native_checkout/native-proof"
python3 -m venv "$native_tools/python"
"$native_tools/python/bin/python" -m pip install --disable-pip-version-check \
  'PyYAML==6.0.3' 'Pillow==11.3.0'

native_zip="$native_cache/Godot_v4.6.3-stable_linux.x86_64.zip"
native_zip_sha=d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3
if ! printf '%s  %s\n' "$native_zip_sha" "$native_zip" | sha256sum -c - >/dev/null 2>&1; then
  curl --fail --location --retry 3 --connect-timeout 30 --max-time 240 \
    https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_linux.x86_64.zip \
    --output "$native_zip.download"
  printf '%s  %s\n' "$native_zip_sha" "$native_zip.download" | sha256sum -c -
  mv "$native_zip.download" "$native_zip"
fi
printf '%s  %s\n' "$native_zip_sha" "$native_zip" | sha256sum -c -
unzip -oq "$native_zip" -d "$native_tools/bin"
native_engine="$native_tools/bin/Godot_v4.6.3-stable_linux.x86_64"
printf '%s  %s\n' f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3 "$native_engine" | sha256sum -c -
chmod +x "$native_engine"
ln -sfn Godot_v4.6.3-stable_linux.x86_64 "$native_tools/bin/godot"
test "$("$native_engine" --version)" = 4.6.3.stable.official.7d41c59c4
"$native_engine" --version
dpkg-query -W -f='${binary:Package} ${Version}\n' \
  xvfb libgl1-mesa-dri mesa-vulkan-drivers python3 fonts-dejavu-core \
  > "$native_checkout/native-proof/platform-packages.txt"
"$native_tools/python/bin/python" -m pip freeze > "$native_checkout/native-proof/python-packages.txt"
if test "${GITHUB_ACTIONS:-}" = true && test -n "${GITHUB_PATH:-}"; then
  printf '%s\n' "$native_tools/bin" "$native_tools/python/bin" >> "$GITHUB_PATH"
fi
printf '%s\n' '[NativeGitLabSetup] PASS: exact engine archive, binary, version and installed tools'
