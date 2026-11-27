var LOG = function (s) { console.log("[SN] " + s); };

var il2cpp = null;
function lib() {
  if (!il2cpp) il2cpp = Process.findModuleByName("libil2cpp.so");
  return il2cpp;
}
function fn(rva, ret, args) {
  return new NativeFunction(lib().base.add(rva), ret, args);
}

var OFF = {
  gameModeStatic: 0x0,
  playersArray: 0x0,
  playerPos: 0x0,
  playerHp: 0x0,
  projectileArray: 0x0,
  fire: 0x0
};

var SN = globalThis.SN || (globalThis.SN = { aim: true, dodge: true });

setInterval(function () {
  var m = lib();
  if (!m) return;
  LOG("alive base=" + m.base + " aim=" + SN.aim + " dodge=" + SN.dodge);
}, 5000);

globalThis.snFire = function (dx, dy) {
  if (!lib() || !OFF.fire) return false;
  try {
    fn(OFF.fire, "void", ["pointer", "float", "float"])(lib().base, dx, dy);
    return true;
  } catch (e) { LOG("fire err: " + e); return false; }
};
