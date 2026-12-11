(function () {
  try {
    var a = Java.use("android.app.ActivityThread").currentApplication();
    var d = a.getExternalFilesDir(null);
    var p = d ? d.getAbsolutePath() : "/data/local/tmp";
    var f = new File(p + "/boot.txt", "a");
    f.write("loaded " + Date.now() + "\n");
    f.close();
  } catch (e) {}
})();
(function () {
  try {
    var a = Java.use("android.app.ActivityThread").currentApplication();
    var d = a.getExternalFilesDir(null);
    var f = new File(d.getAbsolutePath() + "/boot.txt", "a");
    f.write("loaded " + Date.now() + "\n");
    f.close();
  } catch (e) {}
})();
var LOG = function (s) { console.log("[SN] " + s); };
var MAGIC = 0xFAB11BAF;
var gotMod = false, gotMeta = false, SIG = null;

function app() {
  try { return Java.use("android.app.ActivityThread").currentApplication(); } catch (e) { return null; }
}

function outDir() {
  try {
    var a = app();
    var d = a && a.getExternalFilesDir(null);
    if (d) return d.getAbsolutePath();
  } catch (e) {}
  return "/data/local/tmp";
}

function origSig() {
  if (SIG) return SIG;
  var a = app();
  var is = a.getAssets().open("sn_cert.der");
  var BAOS = Java.use("java.io.ByteArrayOutputStream");
  var baos = BAOS.$new();
  var buf = Java.array("byte", new Array(4096).fill(0));
  var n = 0;
  while ((n = is.read(buf)) > 0) baos.write(buf, 0, n);
  is.close();
  SIG = Java.use("android.content.pm.Signature").$new(baos.toByteArray());
  LOG("подпись подменена");
  return SIG;
}

Java.perform(function () {
  var PM = Java.use("android.content.pm.PackageManager");
  function spoof(info, flags) {
    if (!info) return info;
    try {
      if ((flags & 64) !== 0) info.signatures.value = Java.array("android.content.pm.Signature", [origSig()]);
    } catch (e) { LOG("spoof: " + e); }
    return info;
  }
  try {
    PM.getPackageInfo.overload("java.lang.String", "int").implementation = function (p, f) {
      return spoof(this.getPackageInfo(p, f), f);
    };
  } catch (e) { LOG("hook pkg: " + e); }
  try {
    PM.getPackageArchiveInfo.overload("java.lang.String", "int").implementation = function (p, f) {
      return spoof(this.getPackageArchiveInfo(p, f), f);
    };
  } catch (e) {}
  try {
    PM.getPackageSignatures.overload().implementation = function () {
      return Java.array("android.content.pm.Signature", [origSig()]);
    };
  } catch (e) {}
});

function writeChunks(buf, base) {
  var CH = 8 * 1024 * 1024, i = 0, n = 0, parts = [];
  while (i < buf.byteLength) {
    var s = buf.slice(i, Math.min(i + CH, buf.byteLength));
    var name = base + ".part" + ("0" + n).slice(-2);
    var f = new File(outDir() + "/" + name, "wb");
    f.write(s); f.close();
    parts.push(name);
    i += CH; n++;
  }
  var mf = new File(outDir() + "/" + base + ".parts", "w");
  mf.write(parts.join("\n")); mf.close();
  LOG("частей " + n + ": " + base);
}

var t = setInterval(function () {
  if (gotMod) return;
  var m = Process.findModuleByName("libil2cpp.so");
  if (!m) return;
  gotMod = true;
  clearInterval(t);
  LOG("libil2cpp: " + m.base + " " + m.size);
  try { writeChunks(m.base.readByteArray(m.size), "libil2cpp.so"); } catch (e) { LOG("mod: " + e); }
}, 1000);

function grabMeta() {
  if (gotMeta) return;
  Process.enumerateRanges("r--").forEach(function (r) {
    try {
      if (gotMeta || Memory.readU32(r.base) !== MAGIC) return;
      gotMeta = true;
      LOG("metadata: " + r.base + " " + r.size);
      writeChunks(Memory.readByteArray(r.base, r.size), "global-metadata.dat");
    } catch (e) {}
  });
}

var ip = Module.findExportByName("libil2cpp.so", "il2cpp_init");
if (ip) Interceptor.attach(ip, { onLeave: grabMeta });
setInterval(function () { if (!gotMeta) grabMeta(); }, 2000);
