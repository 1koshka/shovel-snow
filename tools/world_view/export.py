"""Выгружает построенный мир в tools/world_view/world.json (версия плейса — последняя сохранённая
или --version N). Затем: python3 -m http.server в корне и открыть tools/world_view/view.html."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import cloud_test

args = sys.argv[1:]
u, p, k = cloud_test.env()
if "--version" in args:
    version = int(args[args.index("--version") + 1])
else:
    version = cloud_test.save_version(u, p, k)
res, err = cloud_test.run(u, p, k, version, os.path.join(HERE, "export.luau"))
if err:
    sys.exit(err)
data = json.loads(res["json"])
out = os.path.join(HERE, "world.json")
json.dump(data, open(out, "w"))
print(f"версия {version}: деталей {len(data['parts'])}, точек рельефа {len(data['terrain'])} -> {out}")
