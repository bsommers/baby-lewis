#!/bin/sh
# Install the MPFB Blender extension (pinned, hash-checked) into a project-local Blender user dir. Never system-wide.
# usage: tools/chars/install_mpfb.sh [blender-home-dir]   (default /datanapps/tools/blender-user, or $P1A_BLENDER_HOME)
set -eu
HOME_DIR="${1:-${P1A_BLENDER_HOME:-/datanapps/tools/blender-user}}"
VER=2.0.18
SHA=c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad
URL="https://extensions.blender.org/download/sha256:$SHA/add-on-mpfb-v$VER.zip"
mkdir -p "$HOME_DIR/config" "$HOME_DIR/scripts" "$HOME_DIR/extensions"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
curl -sSL -o "$TMP/mpfb.zip" "$URL"
echo "$SHA  $TMP/mpfb.zip" | sha256sum -c -
BLENDER_USER_CONFIG="$HOME_DIR/config" BLENDER_USER_SCRIPTS="$HOME_DIR/scripts" BLENDER_USER_EXTENSIONS="$HOME_DIR/extensions" \
  blender -b --command extension install-file -r user_default --enable "$TMP/mpfb.zip"
echo "MPFB $VER installed under $HOME_DIR (source tools/chars/env.sh to use it)"
