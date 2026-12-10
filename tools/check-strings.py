"""Every string key used in the Swift sources must exist in Localizable.strings (and report unused ones)."""
import re, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent / "app" / "GeoSports"
strings = (root / "Resources" / "en.lproj" / "Localizable.strings").read_text(encoding="utf-8")
defined = set(re.findall(r'^"([^"]+)"\s*=', strings, re.M))
key = re.compile(r'"([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+)"')
used, dynamic = {}, []
for f in root.rglob("*.swift"):
    for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
        code = line.split("//")[0] if "://" not in line else line
        for m in key.finditer(code):
            k = m.group(1)
            before = code[:m.start()]
            if re.search(r'(accessibilityIdentifier|Image|forResource|systemName|forKey|AppStorage|value|Notification\.Name|named|identifier|Shop|let yearlyID|let monthlyID)\s*[\(:=]\s*$', before): continue
            if re.search(r'(yearlyID|monthlyID)\s*=\s*$', before): continue
            if k.startswith(("lv.geosports", "geosports.app", "mortukans.")) or k.endswith((".json", ".jpg", ".png", ".html")): continue
            used.setdefault(k, f"{f.name}:{n}")
        for m in re.finditer(r'"([a-z]+\.\\\([a-z]+\)\.[a-z]+)"', code): dynamic.append(m.group(1))
prefixes = {k.split(".")[0] for k in defined}
used = {k: v for k, v in used.items() if k.split(".")[0] in prefixes}
missing = {k: v for k, v in used.items() if k not in defined}
for k, v in sorted(missing.items()): print("MISSING", k, v)
unused = sorted(defined - set(used) - {k for k in defined if re.match(r'onb\.[123]\.', k)})
print("unused:", ", ".join(unused))
print(f"{len(used)} keys used, {len(defined)} defined, {len(missing)} missing; dynamic: {sorted(set(dynamic))}")
sys.exit(1 if missing else 0)
