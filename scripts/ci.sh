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
sudo apt-get install -y -qq xz-utils zipalign unzip file openssl

curl -fsSL --retry 3 -o "$W/apktool.jar" https://github.com/iBotPeaches/Apktool/releases/download/v2.9.3/apktool_2.9.3.jar
curl -fsSL --retry 3 -o "$W/uber.jar" https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar
curl -fsSL --retry 3 -o "$W/il2cpp.zip" https://github.com/Perfare/Il2CppDumper/releases/download/v6.7.46/Il2CppDumper-net7-v6.7.46.zip
unzip -q -o "$W/il2cpp.zip" -d "$W/il2cpp"

curl -fsSL --retry 3 -o /tmp/g.xz "https://github.com/frida/frida/releases/download/$FRIDA/frida-gadget-$FRIDA-android-arm64.so.xz"
xz -d -f /tmp/g.xz
cp /tmp/g "$W/payload/libgadget.so"
say "gadget_size=$(stat -c%s "$W/payload/libgadget.so" 2>/dev/null || echo 0)"

cd "$W" || exit 1

if [ -n "$URL" ]; then
  curl -sSL --retry 5 --retry-all-errors --retry-delay 5 --max-time 1800 \
    -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36" \
    -e "https://nulls.gg/ru/servers/nulls-brawl/download/" \
    "$URL" -o app.apk
else
  cp input/app.apk app.apk
fi

say "size=$(stat -c%s app.apk 2>/dev/null || echo 0)"

CERT=$(unzip -Z1 app.apk 2>/dev/null | grep -E '^META-INF/.*\.(RSA|EC|DSA)$' | head -1)
if [ -n "$CERT" ]; then
  unzip -p app.apk "$CERT" > /tmp/c.p7 2>/dev/null
  openssl pkcs7 -inform DER -in /tmp/c.p7 -print_certs 2>/dev/null > /tmp/c.pem
  openssl x509 -in /tmp/c.pem -outform DER 2>/dev/null > /tmp/c.der
  say "cert_size=$(stat -c%s /tmp/c.der 2>/dev/null || echo 0)"
else
  say "cert=notfound"
fi

SO=""
MD=""
if [ -f input/libil2cpp.so.parts ]; then
  : > libil2cpp.so
  while read -r p; do cat "input/$p" >> libil2cpp.so; done < input/libil2cpp.so.parts
  SO="libil2cpp.so"
fi
if [ -f input/global-metadata.dat.parts ]; then
  : > global-metadata.dat
  while read -r p; do cat "input/$p" >> global-metadata.dat; done < input/global-metadata.dat.parts
  MD="global-metadata.dat"
fi
say "uploaded_so=${SO:-none} uploaded_md=${MD:-none}"

if [ -z "$SO" ] || [ -z "$MD" ]; then
  unzip -o -q app.apk -d x 2>/dev/null || true
  if [ -z "$SO" ]; then SO=$(find x -name 'libil2cpp.so' 2>/dev/null | head -1); fi
  if [ -z "$MD" ]; then MD=$(find x -name 'global-metadata.dat' 2>/dev/null | head -1); fi
fi
say "so=${SO:-none} meta=${MD:-none}"

if [ "$MODE" = "dump" ]; then
  if [ -z "$SO" ] || [ -z "$MD" ]; then
    say "нет пары so+meta"
    exit 0
  fi
  cd il2cpp
  dotnet Il2CppDumper.dll "$W/$SO" "$W/$MD" "$W/dump" 2>&1 | tee "$W/report/dump.log" | tail -30
  say "dump files=$(find "$W/dump" -type f | wc -l)"
  exit 0
fi

java -jar "$W/apktool.jar" d -f --use-aapt2 app.apk -o work || { say "apktool d FAIL"; exit 1; }
say "manifest=$(test -f work/AndroidManifest.xml && echo yes || echo no) lib=$(ls work/lib 2>/dev/null | tr '\n' '|')"

INJ=scripts/inject.py
if [ ! -f "$INJ" ]; then INJ=payload/scripts/inject.py; fi
say "inject_script=$INJ"
python3 "$INJ" work > "$W/report/inject.log" 2>&1
RC=$?
tail -5 "$W/report/inject.log" | while read -r l; do note "$l"; done
if [ "$RC" -ne 0 ]; then
  say "inject FAIL: $(tail -5 "$W/report/inject.log" | tr '\n' '|')"
  exit 1
fi
say "inject ok"
for sf in $(grep -rl 'signatures' work --include='*.smali' 2>/dev/null | head -3); do
  say "sigfile $sf"
  say "$(grep -n -B8 -A30 'signatures' "$sf" 2>/dev/null | tr '\n' '~' | cut -c1-1400)"
done
for sf in $(grep -rl 'signatures' work --include='*.smali' 2>/dev/null | head -3); do
  say "sigfile $sf"
  say "$(grep -n -B8 -A30 'signatures' "$sf" 2>/dev/null | tr '\n' '~' | cut -c1-1400)"
done

java -jar "$W/apktool.jar" b --use-aapt2 work -o patched-unsigned.apk || { say "apktool b FAIL"; exit 1; }
say "built=$(stat -c%s patched-unsigned.apk 2>/dev/null || echo 0)"

java -jar "$W/uber.jar" -a patched-unsigned.apk -o out || { say "sign FAIL"; exit 1; }
say "signed=$(ls out 2>/dev/null | tr '\n' '|')"
say "готово"
