#!/usr/bin/env bash
# Patches the freshly generated Flutter Android project for K2Ran and installs
# the Blood core shared library into jniLibs.
set -euo pipefail

cd "$(dirname "$0")/.."

so_path="${1:-core/build/libk2ran_core.so}"
if [ ! -f "$so_path" ]; then
  echo "Missing Blood core library: $so_path" >&2
  exit 1
fi

gradle_file=""
if [ -f android/app/build.gradle.kts ]; then
  gradle_file="android/app/build.gradle.kts"
elif [ -f android/app/build.gradle ]; then
  gradle_file="android/app/build.gradle"
else
  echo "No android/app/build.gradle(.kts) found" >&2
  exit 1
fi

python3 - "$gradle_file" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text()

# Blood's android-arm64 target is built against API 28; the core only ships arm64-v8a.
if path.suffix == ".kts":
    if re.search(r"minSdk\s*=", text):
        text = re.sub(r"minSdk\s*=\s*[^\n]+", "minSdk = 28", text, count=1)
    else:
        text = re.sub(r"minSdkVersion\s+[^\n]+", "minSdkVersion 28", text, count=1)
    if "abiFilters" not in text:
        text = re.sub(
            r"(minSdk\s*=\s*28[ \t]*\n)",
            r"\1        ndk {\n            abiFilters += listOf(\"arm64-v8a\")\n        }\n",
            text,
            count=1,
        )
else:
    if re.search(r"minSdkVersion\s+", text):
        text = re.sub(r"minSdkVersion\s+[^\n]+", "minSdkVersion 28", text, count=1)
    if "abiFilters" not in text:
        text = re.sub(
            r"(minSdkVersion\s+28[ \t]*\n)",
            r"\1        ndk {\n            abiFilters \"arm64-v8a\"\n        }\n",
            text,
            count=1,
        )

path.write_text(text)
PY

mkdir -p android/app/src/main/jniLibs/arm64-v8a
cp "$so_path" android/app/src/main/jniLibs/arm64-v8a/libk2ran_core.so

manifest="android/app/src/main/AndroidManifest.xml"
if [ -f "$manifest" ]; then
  sed -i -E 's/android:label="[^"]*"/android:label="K2Ran"/' "$manifest"
fi

echo "Prepared Android project with $(basename "$so_path")"
grep -n "minSdk\|abiFilters" "$gradle_file" || true
