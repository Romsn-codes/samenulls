#!/usr/bin/env bash
set -u
MODE="${1:-dump}"
URL="${2:-}"
FRIDA="${3:-16.5.2}"
W="$GITHUB_WORKSPACE"
mkdir -p "$W/x" "$W/dump" "$W/report" "$W/out"
F="$W/report/facts.txt"
: > "$F"
note() { echo "$1" >> "$F"; }
say() { echo "$1" | tee -a "$F"; echo "::error::$1"; }

sudo apt-get update -qq
sudo apt-get install -y -qq xz-utils zipalign unzip file

curl -fsSL --retry 3 -o "$W/apktool.jar" https://github.com/iBotPeaches/Apktool/releases/download/v2.9.3/apktool_2.9.3.jar
curl -fsSL --retry 3 -o "$W/uber.jar" https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar
curl -fsSL --retry 3 -o "$W/il2cpp.zip" https://github.com/Perfare/Il2CppDumper/releases/download/v6.7.46/Il2CppDumper-net7-v6.7.46.zip
unzip -q -o "$W/il2cpp.zip" -d "$W/il2cpp"

curl -fsSL --retry 3 -o /tmp/g.xz "https://github.com/frida/frida/releases/download/$FRIDA/frida-gadget-$FRIDA-android-arm64.so.xz" \
  && xz -d -f /tmp/g.xz \
  && cp /tmp/g "$W/payload/libgadget.so" \
  && note "gadget ok" || note "gadget FAIL"

cd "$W" || exit 1

if [ -n "$URL" ]; then
  curl -sSL --retry 5 --retry-all-errors --retry-delay 5 --max-time 1800 \
    -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36" \
    -H "Accept: */*" -e "https://nulls.gg/ru/servers/nulls-brawl/download/" \
    "$URL" -o app.apk
else
  cp input/app.apk app.apk
fi

LIST="$W/report/entries.txt"
zipinfo -1 app.apk > "$LIST" 2>/dev/null || true
say "entries=$(wc -l < "$LIST")"
say "libs=$(grep -cE '^lib/' "$LIST") so=$(grep -cE '\.so$' "$LIST") meta=$(grep -ci 'metadata' "$LIST") il2=$(grep -ci 'il2cpp' "$LIST") apks=$(grep -cE '\.apk$' "$LIST")"
say "lib=$(grep -E '^lib/' "$LIST" | head -20 | tr '\n' '|')"
say "assets=$(grep -E '^assets/[^/]+$' "$LIST" | head -15 | tr '\n' '|')"
say "assets2=$(grep -E '^assets/[^/]+/[^/]+$' "$LIST" | head -15 | tr '\n' '|')"

unzip -o -q app.apk -d x 2>/dev/null || true

SO=$(find x -name 'libil2cpp.so' 2>/dev/null | sort | head -1)
MD=$(find x -name 'global-metadata.dat' 2>/dev/null | head -1)
say "so=${SO:-none} meta=${MD:-none}"

if [ "$MODE" = "dump" ]; then
  if [ -z "$SO" ] || [ -z "$MD" ]; then
    say "нативка не найдена"
    exit 0
  fi
  cd il2cpp
  dotnet Il2CppDumper.dll "$W/$SO" "$W/$MD" "$W/dump" 2>&1 | tee "$W/report/dump.log" | tail -40
  say "dump files=$(find "$W/dump" -type f | wc -l)"
  exit 0
fi

java -jar "$W/apktool.jar" d -f --use-aapt2 app.apk -o work || { say "apktool d FAIL"; exit 1; }
python3 scripts/inject.py work || { say "inject FAIL"; exit 1; }
java -jar "$W/apktool.jar" b --use-aapt2 work -o patched-unsigned.apk || { say "apktool b FAIL"; exit 1; }
java -jar "$W/uber.jar" -a patched-unsigned.apk -o out || { say "sign FAIL"; exit 1; }
ls -l out
say "готово"
