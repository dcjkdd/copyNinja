#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ARCHITECTURE="$(uname -m)"
BUILD_DIR="$ROOT_DIR/.build/service-checks"
MODULE_CACHE_DIR="$BUILD_DIR/module-cache"
EXECUTABLE="$BUILD_DIR/copyNinja-service-checks"

mkdir -p "$BUILD_DIR" "$MODULE_CACHE_DIR"

swiftc \
  -target "$ARCHITECTURE-apple-macosx13.0" \
  -module-cache-path "$MODULE_CACHE_DIR" \
  "$ROOT_DIR/Sources/CopyNinja/Models/ClipItem.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Models/PasteMode.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/ClipboardMonitor.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/ClipSearchIndex.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/ClipStore.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/PasteboardPayloadBuilder.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/PasteboardSafety.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/PasteboardWriteGate.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/PasteTransformer.swift" \
  "$ROOT_DIR/Sources/CopyNinja/Services/SearchNormalizer.swift" \
  "$ROOT_DIR/Tests/CopyNinjaTests/ServiceChecks.swift" \
  -lsqlite3 \
  -o "$EXECUTABLE"

"$EXECUTABLE"
