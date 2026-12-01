"""Structural check of the PIP-GO companion .ipa before a Windows signing tool touches it.

Usage: python3 -I tools/check-ipa.py PIP-GO-unsigned.ipa
Checks the iPhone container, the embedded Watch app, the complication, bundle-ID nesting, the Info.plist keys
watchOS validates at install time, and that the watch binary contains arm64_32 (Apple S8 in the SE 2nd gen).
"""
import io, plistlib, struct, sys, zipfile

CPU = {0x0100000C: "arm64", 0x0200000C: "arm64_32", 0x0000000C: "arm"}
failures = []

def check(ok, label):
    print(("PASS " if ok else "FAIL ") + label)
    if not ok: failures.append(label)

def archs(data):
    magic = struct.unpack(">I", data[:4])[0]
    if magic in (0xCAFEBABE, 0xCAFEBABF):
        n = struct.unpack(">I", data[4:8])[0]
        return [CPU.get(struct.unpack(">I", data[8 + i * 20:12 + i * 20])[0], "?") for i in range(n)]
    return [CPU.get(struct.unpack("<I", data[4:8])[0], "?")]

def main(path):
    z = zipfile.ZipFile(path)
    names = z.namelist()
    def plist(p): return plistlib.load(io.BytesIO(z.read(p)))
    apps = sorted({n.split("/")[1] for n in names if n.startswith("Payload/") and n.count("/") >= 2 and n.split("/")[1].endswith(".app")})
    check(apps == ["PIP-GO.app"], f"single Payload app: {apps}")
    base = "Payload/PIP-GO.app/"
    ios = plist(base + "Info.plist")
    ios_id = ios.get("CFBundleIdentifier", "")
    check(bool(ios_id), f"iPhone bundle id {ios_id}")
    check(ios.get("CFBundleExecutable") and base + ios["CFBundleExecutable"] in names, "iPhone executable present")
    check("arm64" in archs(z.read(base + ios["CFBundleExecutable"])), "iPhone binary has arm64")
    watch = base + "Watch/PIP-GO.app/"
    check(watch + "Info.plist" in names, "Watch app embedded at PIP-GO.app/Watch/PIP-GO.app")
    if watch + "Info.plist" not in names: return
    w = plist(watch + "Info.plist")
    w_id = w.get("CFBundleIdentifier", "")
    check(w_id.startswith(ios_id + "."), f"watch bundle id {w_id} nested under {ios_id}")
    check(w.get("WKApplication") is True, "WKApplication = YES")
    check("WKWatchOnly" not in w, "WKWatchOnly absent (companion delivery)")
    check(w.get("WKCompanionAppBundleIdentifier") == ios_id, f"WKCompanionAppBundleIdentifier = {w.get('WKCompanionAppBundleIdentifier')}")
    check(w.get("WKRunsIndependentlyOfCompanionApp") is True, "WKRunsIndependentlyOfCompanionApp = YES")
    check(w.get("UIDeviceFamily") == [4], "UIDeviceFamily = [4] (watch)")
    modes = w.get("WKBackgroundModes", [])
    check(len(modes) == len(set(modes)), f"WKBackgroundModes {modes} has no duplicates")
    urls = [u.get("CFBundleURLName") for u in w.get("CFBundleURLTypes", [])]
    check(urls.count("pipgo") == 1, f"pipgo:// registered once ({urls})")
    mv = tuple(int(x) for x in str(w.get("MinimumOSVersion", "99")).split("."))
    check(mv <= (26, 6, 1), f"MinimumOSVersion {w.get('MinimumOSVersion')} <= 26.6.1")
    a = archs(z.read(watch + w["CFBundleExecutable"]))
    check("arm64_32" in a, f"watch binary archs {a} include arm64_32 (S8)")
    check(any(n.startswith(watch + "pipgo") or n == watch + "module-registry.json" for n in names), "module-registry.json bundled")
    check(any(u.get("CFBundleURLSchemes") == ["pipgo"] for u in w.get("CFBundleURLTypes", [])), "pipgo:// URL scheme registered")
    ext = [n for n in names if n.startswith(watch + "PlugIns/") and n.endswith(".appex/Info.plist")]
    check(len(ext) == 1, f"one complication extension: {ext}")
    for e in ext:
        p = plist(e)
        check(p.get("NSExtension", {}).get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension", "complication is a WidgetKit extension")
        check(p.get("CFBundleIdentifier", "").startswith(w_id + "."), f"complication id {p.get('CFBundleIdentifier')} nested under {w_id}")
        exe = e.rsplit("/", 1)[0] + "/" + p["CFBundleExecutable"]
        check("arm64_32" in archs(z.read(exe)), "complication binary includes arm64_32")
    signed = [n for n in names if n.endswith("_CodeSignature/CodeResources")]
    print(f"INFO code signatures present: {len(signed)} (none or ad-hoc only; the Windows signing tool re-signs with your free Apple Account)")
    print("RESULT", "PASS" if not failures else f"FAIL ({len(failures)})")
    return 1 if failures else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
