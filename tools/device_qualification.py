"""Collect limited Android device facts from exactly one attached ADB device.
No installation, logcat, serial, account identifiers or device modifications.
"""
import json
import re
import subprocess
import sys

def run(*args):
    return subprocess.check_output(["adb",*args],text=True,timeout=20,stderr=subprocess.DEVNULL).strip()
def main():
    devices=[line.split() for line in run("devices").splitlines()[1:] if line.strip()]
    if len(devices)!=1 or devices[0][1]!="device":
        raise ValueError("connect_exactly_one_authorized_android_device")
    def prop(name):return run("shell","getprop",name)
    package=run("shell","dumpsys","package","tech.manjo.astral")
    code=re.search(r"\bversionCode=(\d+)",package)
    version=re.search(r"\bversionName=([^\s]+)",package)
    if not code or not version:raise ValueError("astral_not_installed")
    report={
        "checkout_commit":subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip(),
        "model":prop("ro.product.model"),"android":prop("ro.build.version.release"),
        "sdk":prop("ro.build.version.sdk"),"abi":prop("ro.product.cpu.abi"),
        "emulator_hint":prop("ro.kernel.qemu")=="1" or prop("ro.boot.qemu")=="1" or devices[0][0].startswith("emulator-"),
        "version_code":int(code.group(1)),"version":version.group(1),
        "debuggable_hint":bool(re.search(r"\bDEBUGGABLE\b",package)),
        "checks":{"launch":None,"offline_onboarding":None,"practice":None,"combat":None,"save_restore":None,"account_keyboard":None,"beta_invite_tls":None,"recovery":None,"network_interruption":None,"performance":None},
        "scope":"Device facts only; null checks require manual physical tests. Not APK signer or commit attestation."
    }
    print(json.dumps(report,indent=2))
    if report["version_code"]!=40 or report["version"]!="0.0.40":return 1
    return 0
if __name__=="__main__":
    try:sys.exit(main())
    except Exception as exc:
        print("device_qualification_failed:"+type(exc).__name__,file=sys.stderr)
        sys.exit(1)
