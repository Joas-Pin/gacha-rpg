"""Local-only Compose probes; no credentials or application data printed."""
import sys
import time
from pathlib import Path
from urllib.request import urlopen

def main():
    if sys.argv[1:] in (["dispatcher"],["consumer"]):
        age=time.time()-Path("/tmp/authority-"+sys.argv[1]+"-heartbeat").stat().st_mtime
        return 0 if 0<=age<=30 else 1
    if sys.argv[1:] == ["observer"]:
        for _ in range(3):
            try:
                with urlopen("http://127.0.0.1:9101/metrics",timeout=8) as response:
                    metrics=response.read().decode().splitlines()
                if "astral_authority_postgres_up 1" in metrics and "astral_authority_redis_up 1" in metrics:
                    return 0
            except Exception:
                pass
            time.sleep(0.3)
    return 1

if __name__=="__main__":
    try:
        sys.exit(main())
    except Exception:
        sys.exit(1)
