Java.perform(function () {});
var magic = 0xFAB11BAF;
var saved = false;

var p = Module.findExportByName("libil2cpp.so", "il2cpp_init");
if (!p) {
  console.log("[SN] il2cpp_init не найден");
} else {
  Interceptor.attach(p, {
    onLeave: function () {
      if (saved) return;
      saved = true;
      Process.enumerateRanges("r--").forEach(function (r) {
        try {
          if (Memory.readU32(r.base) !== magic) return;
          console.log("[SN] metadata @ " + r.base + " size " + r.size);
          var f = new File("/data/local/tmp/global-metadata.dat", "wb");
          f.write(Memory.readByteArray(r.base, r.size));
          f.close();
          console.log("[SN] сохранено");
        } catch (e) {}
      });
    }
  });
  console.log("[SN] хук стоит, перезапусти игру");
}
