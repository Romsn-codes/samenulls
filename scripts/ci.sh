#!/usr/bin/env bash
set -u
MODE="${1:-dump}"
URL="${2:-}"
FRIDA="${3:-16.5.2}"
W="$GITHUB_WORKSPACE"
mkdir -p "$W/x" "$W/dump" "$W/report" "$W/out"
F="$W/report/facts.txt"
: > "$F"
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
  && say "gadget ok" || say "gadget FAIL"

cd "$W" || exit 1

if [ -n "$URL" ]; then
  curl -sSL --retry 5 --retry-all-errors --retry-delay 5 --max-time 1800 \
    -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36" \
    -H "Accept: */*" -e "https://nulls.gg/ru/servers/nulls-brawl/download/" \
    "$URL" -o app.apk
else
  cp input/app.apk app.apk
fi

say "size=$(stat -c%s app.apk 2>/dev/null || echo 0)"
say "type=$(file -b app.apk 2>/dev/null || echo none)"
say "head=$(head -c 60 app.apk 2>/dev/null | tr -d '\0' | tr '\n' ' ')"
unzip -l app.apk 2>&1 | wc -l | while read -r l; do say "zip_lines: $l"; done
unzip -tq app.apk 2>&1 | tail -5 | while read -r l; do say "test: $l"; done
unzip -l app.apk 2>&1 | head -25 | while read -r l; do say "raw: $l"; done
df -h "$W" | tail -1 | while read -r l; do say "disk: $l"; done

WORK=app.apk
if unzip -l app.apk 2>/dev/null | grep -qiE '\.(apk|xapk)$'; then
  say "container=yes"
  mkdir -p splits
  unzip -o -q app.apk '*.apk' '*.xapk' -d splits 2>/dev/null || true
  ls -l splits 2>/dev/null | head -20 | while read -r l; do say "split: $l"; done
  find splits -type f 2>/dev/null | head -20 | while read -r l; do say "splitfile: $l"; done
  for c in $(find splits -type f -name '*.apk' 2>/dev/null); do
    if unzip -l "$c" 2>/dev/null | grep -q 'AndroidManifest.xml'; then WORK="$c"; break; fi
  done
else
  say "container=no"
fi
say "work=$WORK"

unzip -o -q "$WORK" -d x 2>/dev/null || true
for c in $(find splits -type f -name '*.apk' 2>/dev/null); do
  unzip -o -q "$c" -d x 2>/dev/null || true
done
find x -name '*.zip' -size +1k 2>/dev/null | head -5 | while read -r z; do
  unzip -o -q "$z" -d x/_nested 2>/dev/null || true
done

SO=$(find x -name 'libil2cpp.so' 2>/dev/null | sort | head -1)
MD=$(find x -name 'global-metadata.dat' 2>/dev/null | head -1)
say "so=${SO:-none}"
say "meta=${MD:-none}"
unzip -l app.apk 2>/dev/null | grep -iE '\.(apk|xapk|so|dat|zip)$' | head -40 | while read -r l; do say "ent: $l"; done
find x -maxdepth 2 -type d 2>/dev/null | head -25 | while read -r l; do say "dir: $l"; done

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

java -jar "$W/apktool.jar" d -f --use-aapt2 "$WORK" -o work || { say "apktool d FAIL"; exit 1; }
python3 scripts/inject.py work || { say "inject FAIL"; exit 1; }
java -jar "$W/apktool.jar" b --use-aapt2 work -o patched-unsigned.apk || { say "apktool b FAIL"; exit 1; }
java -jar "$W/uber.jar" -a patched-unsigned.apk -o out || { say "sign FAIL"; exit 1; }
ls -l out
say "готово"
