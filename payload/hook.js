var LOG = function (s) { console.log("[SN] " + s); };
var MAGIC = 0xFAB11BAF;
var gotMod = false, gotMeta = false;

function outDir() {
  try {
    var A = Java.use("android.app.ActivityThread");
    var app = A.currentApplication();
    var d = app.getExternalFilesDir(null);
    if (d) return d.getAbsolutePath();
  } catch (e) {}
  return "/data/local/tmp";
}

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
  LOG("записано " + n + " частей: " + base);
}

var t = setInterval(function () {
  if (gotMod) return;
  var m = Process.findModuleByName("libil2cpp.so");
  if (!m) return;
  gotMod = true;
  clearInterval(t);
  LOG("libil2cpp в памяти: " + m.base + " size " + m.size);
  try { writeChunks(m.base.readByteArray(m.size), "libil2cpp.so"); } catch (e) { LOG("mod: " + e); }
}, 1000);

function grabMeta() {
  if (gotMeta) return;
  Process.enumerateRanges("r--").forEach(function (r) {
    try {
      if (gotMeta || Memory.readU32(r.base) !== MAGIC) return;
      gotMeta = true;
      LOG("metadata: " + r.base + " size " + r.size);
      writeChunks(Memory.readByteArray(r.base, r.size), "global-metadata.dat");
    } catch (e) {}
  });
}

var ip = Module.findExportByName("libil2cpp.so", "il2cpp_init");
if (ip) Interceptor.attach(ip, { onLeave: grabMeta });
setInterval(function () { if (!gotMeta) grabMeta(); }, 2000);

var OFF = { gameModeStatic: 0x0, playersArray: 0x0, playerPos: 0x0, playerHp: 0x0, projectileArray: 0x0, fire: 0x0 };
var SN = globalThis.SN || (globalThis.SN = { aim: true, dodge: true });
