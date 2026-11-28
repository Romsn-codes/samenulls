Java.perform(function () {
  var Activity = Java.use("android.app.Activity");
  var LayoutParams = Java.use("android.view.WindowManager$LayoutParams");
  var LinearLayout = Java.use("android.widget.LinearLayout");
  var TextView = Java.use("android.widget.TextView");
  var CheckBox = Java.use("android.widget.CheckBox");
  var PixelFormat = Java.use("android.graphics.PixelFormat");
  var Gravity = Java.use("android.view.Gravity");

  var SN = globalThis.SN || (globalThis.SN = { aim: true, dodge: true });
  var BG = -265883615;
  var FG = -18225673;

  Activity.onCreate.overload("android.os.Bundle").implementation = function (b) {
    this.onCreate(b);
    try { mount(this); } catch (e) { console.log("[SN] menu: " + e); }
  };

  function cb(name, set) {
    return new Java.registerClass({
      name: "ai.samenulls." + name,
      implements: [Java.use("android.widget.CompoundButton$OnCheckedChangeListener")],
      methods: { onCheckedChanged: function (v, c) { set(c); } }
    }).$new();
  }

  function mount(act) {
    var wm = act.getSystemService("window");
    var box = LinearLayout.$new(act);
    box.setOrientation(1);
    box.setBackgroundColor(BG);
    box.setPadding(28, 22, 28, 22);

    var title = TextView.$new(act);
    title.setText("SameNulls");
    title.setTextColor(-5739913);
    title.setTextSize(14);
    box.addView(title);

    var aim = CheckBox.$new(act);
    aim.setText("Aimbot");
    aim.setChecked(SN.aim);
    aim.setTextColor(FG);
    aim.setOnCheckedChangeListener(cb("AimCb", function (c) { SN.aim = c; }));
    box.addView(aim);

    var dod = CheckBox.$new(act);
    dod.setText("Auto dodge");
    dod.setChecked(SN.dodge);
    dod.setTextColor(FG);
    dod.setOnCheckedChangeListener(cb("DodCb", function (c) { SN.dodge = c; }));
    box.addView(dod);

    var lp = LayoutParams.$new(380, -2, 2002, 0x00000008, PixelFormat.TRANSLUCENT.value);
    lp.gravity = Gravity.TOP.value | Gravity.END.value;
    lp.x = 24;
    lp.y = 24;
    lp.token = act.getWindow().getDecorView().getWindowToken();

    wm.addView(box, lp);
  }
});
