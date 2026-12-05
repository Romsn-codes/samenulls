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
  openssl x509 -in /tmp/c.pem -outform DER 2>/dev/null | base64 -w0 > /tmp/c.b64
  say "cert_sha=$(openssl x509 -in /tmp/c.pem -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2)"
  say "cert_b64=$(cat /tmp/c.b64 2>/dev/null)"
else
  say "cert=notfound"
fi

SO=""; MD=""
if [ -f input/libil2cpp.so.parts ]; then
  : > libil2cpp.so
  while read -r p; do cat "input/$p" >> libil2cpp.so; done < input/libil2cpp.so.parts
  SO="libil2cpp.so"
