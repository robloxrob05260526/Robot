"""產生 export_presets.cfg：base（網頁第一包）、more（第二包）、android、windows（整包）。用法：presets.py <專案資料夾> [debug.keystore]"""
import glob, os, sys
D = sys.argv[1]; KS = sys.argv[2] if len(sys.argv) > 2 else ""
MORE = [f"assets/mech/{m}*" for m in "walker kaino samurai alien sniper heavy missiler elite shogun titanx sentinel".split()] + [f"assets/prop/{p}*" for p in "rock1 rock2 rock3 cliff1 cliff2 butte tank. tank_ tree log1 log2 shrub sorrel boulders face moon1 moon2".split()] + [f"assets/tex/{t}*" for t in "sand rock snow".split()] + ["assets/sky/desert*", "assets/sky/snow*", "assets/music/battle2*", "assets/music/orbit*"]
SKIP = ["tests/*", "pipeline/*", "web/*", "build/*", "*.md"]
files = sorted({os.path.relpath(f, D) for p in MORE for f in glob.glob(f"{D}/{p}") if not f.endswith(".import")})
def preset(i, name, plat, filt, exc, extra="", opt="", inc="data/*,assets/mech/mechs.json,assets/prop/props.json"):
    return f'''[preset.{i}]

name="{name}"
platform="{plat}"
runnable={'true' if i != 1 else 'false'}
export_filter="{filt}"
{extra}include_filter="{inc}"
exclude_filter="{','.join(exc)}"
export_path=""
script_export_mode=2

[preset.{i}.options]

{opt}
'''
web = 'variant/extensions_support=false\nvariant/thread_support=false\nvram_texture_compression/for_desktop=true\nvram_texture_compression/for_mobile=true\n'
andr = f'''gradle_build/use_gradle_build=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=5
version/name="3.0.0"
package/unique_name="com.steelfirmament.zero"
package/name="鋼穹：零號協議"
package/signed=true
package/show_as_launcher_app=false
launcher_icons/main_192x192="res://assets/ui/icon.png"
graphics/opengl_debug=false
screen/immersive_mode=true
screen/edge_to_edge=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
keystore/debug="{KS}"
keystore/debug_user="androiddebugkey"
keystore/debug_password="android"
permissions/vibrate=true
permissions/internet=true
permissions/access_network_state=true
permissions/access_wifi_state=true
'''
win = '''binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
debug/export_console_wrapper=0
application/modify_resources=false
'''
open(f"{D}/export_presets.cfg", "w").write(preset(0, "base", "Web", "all_resources", SKIP + files, opt=web) + "\n" + preset(1, "more", "Web", "resources", SKIP, 'export_files=PackedStringArray(' + ", ".join(f'"res://{f}"' for f in files) + ")\n", web, "") + "\n" + preset(2, "android", "Android", "all_resources", SKIP, opt=andr) + "\n" + preset(3, "windows", "Windows Desktop", "all_resources", SKIP, opt=win))
print(len(files), "檔放進第二包")
