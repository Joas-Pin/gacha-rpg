# Private beta playtest checklist

Use synthetic accounts, approved private HTTPS endpoint, explicit invitations and reviewed privacy notice. Record date, checkout commit, APK SHA-256 and signing fingerprint, device model and OS (no serial), tester pseudonym and observed result. Do not include passwords, invitation codes, recovery codes, bearer tokens or screenshots of credentials.

| Area | Test | Expected |
|---|---|---|
| Install | Verify signed APK, install and cold launch | Correct version, no crash |
| Offline | Fresh profile, skip/complete guide, return later | Guide state persists; existing progress untouched |
| Practice | Execute turns, exit, restart | Deterministic training, no currency or profile change |
| Campaign | Formation, battle, loss/retry, victory | Correct gates and one reward per victory |
| Save | Close/reopen after confirmed action | Local state retained; remote separate |
| Combat | Pause/speed/reduced motion/low power | Same rules, readable feedback |
| Mobile | Small landscape and keyboard | Scroll, touch and status usable |
| Beta | Register with invite, reuse, expired, login | One use, safe errors, no guest bypass |
| Recovery | Lost access and recovery code | New login only; sessions revoked |
| Network | Disconnect during battle, retry same key | No duplicate rewards |
| Maintenance | Toggle during pending command | Safe pause and resume |
| Privacy | Structured feedback, access/deletion request | Operator receives request, no accidental deletion |
| Performance | Record startup, FPS, memory and heat during 15 min | Record measured values; flag freezes or overheating |
| Accessibility | Text legibility, motion/audio controls | No required animation, clear labels |

Suggested initial cohort: 3–5 invited adult testers in a controlled private session; owner approval and reviewed notice required first. Suggested stop criteria: crash, duplicate reward, unauthorized access, data loss or inability to recover; keep maintenance enabled until resolved. Prioritize blockers over cosmetics. Complete device and security review with actual evidence before external exposure. No paid gacha.
