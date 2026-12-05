import sys, shutil, pathlib, re

work = pathlib.Path(sys.argv[1])
payload = next((c for c in [pathlib.Path("payload"),
                            pathlib.Path(__file__).resolve().parent.parent / "payload",
                            pathlib.Path(__file__).resolve().parent.parent]
                if (c / "Boot.smali").exists()), pathlib.Path("payload"))

def die(m):
    print("[x] " + m)
    sys.exit(1)

man = work / "AndroidManifest.xml"
if not man.exists():
    die("нет AndroidManifest.xml")

for n in ("Boot.smali", "libgadget.so", "libgadget.config.so"):
    if not (payload / n).exists():
        die("нет payload/" + n)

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
    shutil.copy(payload / name, abi / name)
    print("[+] " + str(abi / name))

smalis = sorted([d for d in work.iterdir() if d.is_dir() and d.name.startswith("smali")])
target = smalis[0] if smalis else work / "smali"
target.mkdir(parents=True, exist_ok=True)
pkgdir = target / "ai" / "samenulls"
pkgdir.mkdir(parents=True, exist_ok=True)
shutil.copy(payload / "Boot.smali", pkgdir / "Boot.smali")
print("[+] " + str(pkgdir / "Boot.smali"))

if re.search(r'android:extractNativeLibs="[^"]*"', t):
    t = re.sub(r'android:extractNativeLibs="[^"]*"', 'android:extractNativeLibs="true"', t, count=1)
    print("[+] extractNativeLibs=true (заменено)")
else:
    t = re.sub(r"<application(\s)", r'<application android:extractNativeLibs="true"\1', t, count=1)
    print("[+] extractNativeLibs=true (добавлено)")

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
