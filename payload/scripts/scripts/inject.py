import sys, shutil, pathlib, re

work = pathlib.Path(sys.argv[1])
payload = pathlib.Path(__file__).resolve().parent.parent / "payload"

def die(m):
    print("[x] " + m)
    sys.exit(1)

man = work / "AndroidManifest.xml"
if not man.exists():
    die("нет AndroidManifest.xml")

t = man.read_text(encoding="utf-8")

m = re.search(r'package="([^"]+)"', t)
pkg = m.group(1) if m else "?"
print("[i] пакет: " + pkg)
if "null" not in pkg.lower():
    print("[!] пакет не похож на Null's")

libs = work / "lib"
if not libs.exists():
    die("нет каталога lib")

abi = libs / "arm64-v8a"
if not abi.exists():
    dirs = [d for d in libs.iterdir() if d.is_dir()]
    if not dirs:
        die("нет ABI")
    abi = dirs[0]
print("[i] ABI: " + abi.name)

for name in ("libgadget.so", "libgadget.config.so"):
    src = payload / name
    if not src.exists():
        die("нет payload/" + name)
    shutil.copy(src, abi / name)
    print("[+] " + str(abi / name))

sm = work / "smali" / "ai" / "samenulls"
sm.mkdir(parents=True, exist_ok=True)
shutil.copy(payload / "Boot.smali", sm / "Boot.smali")
print("[+] Boot.smali")

if "extractNativeLibs" not in t:
    t = t.replace("<application ", '<application android:extractNativeLibs="true" ', 1)
    print("[+] extractNativeLibs")

if "ai.samenulls.boot" not in t:
    prov = ('<provider android:name="ai.samenulls.Boot" '
            'android:authorities="ai.samenulls.boot" '
            'android:exported="false" />')
    t = t.replace("</application>", prov + chr(10) + "</application>", 1)
    print("[+] provider")

man.write_text(t, encoding="utf-8")

hits = []
for p in work.rglob("*.smali"):
    try:
        s = p.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        continue
    if "signatures" in s and ("getPackageInfo" in s or "GET_SIGNATURES" in s):
        hits.append(str(p.relative_to(work)))

print("[i] кандидатов на проверку подписи: " + str(len(hits)))
for h in hits[:25]:
    print("    " + h)
print("[ok] готово")
