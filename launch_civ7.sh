#!/bin/bash

set -o pipefail

cd "$(dirname "$0")" || exit 1

GAME="$HOME/Library/Application Support/Steam/steamapps/common/Sid Meier's Civilization VII/CivilizationVII.app/Contents/MacOS"

env -u DYLD_INSERT_LIBRARIES \
    -u V8_FLAGS \
    HAO_VERBOSE=1 \
    HAO_CRASH_TRACE=1 \
    HAO_NO_FIXUP_THUNKS=1 \
    HAO_EXPERIMENTAL_GUEST_CODE=1 \
    HAO_EXPERIMENTAL_GUEST_CODE_CACHE=1 \
    SteamAppId=1295660 \
    SteamGameId=1295660 \
    ./build/macos-15.0/hao \
    "$GAME/CivilizationVII" \
    2>&1 | tee "civ7_$(date +%Y%m%d_%H%M%S).log"
