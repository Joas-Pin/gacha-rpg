# Premium UI Foundation & Celestial Lobby v0.0.41

## Scope
Celestial UI kit under game/assets/ui/celestial and game/ui/themes, reusable lobby scene and pure read models. Existing controller remains the transitional router: offline callbacks use Profile/Battle, online callbacks use LiveClient and authoritative receipts. Shared navigation maps the six destinations and account/settings explicitly. No network or persistence call is issued by the lobby scene itself. Featured hero selection is independent per mode and is not ownership. The notification mark is derived from actual daily mission eligibility; no fabricated rewards or live banners. Account and diagnostic flows remain accessible. The old server beta minimum stays at 40 for compatibility with installed test clients; v0.0.41 identifies as build 41. No schema or economy change.

## Review
Run Game CI, Android CI and Live Service CI. Inspect game-screenshots/00-inicio.png, 90-celestial-online.png and the five home viewport captures. Check actual Android touch targets, local/remote mode distinction, navigation, loading and pending receipts, reduced motion. The 90 screenshot capture suite is not a golden-image art approval. Owner visual approval is required before merge. A newly painted sanctuary, additional bespoke typography, safe-area/device qualification and full screen parity are subsequent work, not implied by this slice.

## Local
```bash
bash tools/prepare_client.sh "$HOME/.local/bin/godot4.5.2"
"$HOME/.local/bin/godot4.5.2" --path game
```
Use Android Emulator preset for x86_64, Android for ARM64. Existing active beta deployment is not changed by this branch; keep maintenance until operational migration is approved.

## Art review iteration 2
Owner accepted six functional criteria but withheld aesthetic approval. The lobby uses one transparent atmospheric scrim, open emblem navigation, reduced panel density, a larger central hero with ornamented nameplate, a dedicated original vector celestial portal illustration and chapter progress card. The technical footer is hidden in the sanctuary only; online status and pending retry remain visible. Existing details retain legacy HUD and controls. Transition fade is more visible and respects reduced motion and low-power modes. No claim of final art or physical Android validation. Compare actual screenshots before approving.

## Art review iteration 3
Persistent emblem dock and common header/panel style on navigable screens; the account label changes by mode without replacing its emblem. Lobby caption uses a real container row outside the clipped art area; layout captures check name/rarity against the lobby and dock. Display toggle switches between original imported splash illustration and separate game sprite/available cutout rig. The preference is stored in local settings, not gameplay or remote state. Astra, Aurel, Seraphine and available joint pilots reuse existing cutout parts; other heroes use a localized shader and body motion, not a newly authored skeletal model. Splash mode uses subtle framing motion; reduced motion/economy mode resets pose. Missing splash is explicitly disabled. Existing source poses may still resemble one another; new independent poses/rig art remain an artistic production task. Capture suite now targets 97 images; no claim of physical Android or final artistic approval.

## Art review iteration 4: full-bleed splash
Splash replaces the root backdrop beneath the persistent HUD and atmospheric scrim, using KEEP_ASPECT_COVERED. The central model and halo are hidden; the toggle is shorter and retains its touch target. Model mode restores the sanctuary scene and existing rig. Screen navigation resets framing. Current art is cropped centrally to fill differing aspect ratios, not stretched; portrait/square sources need dedicated landscape compositions for optimal framing. Full-bleed source stays static pending professionally authored animated splash assets. The existing 97 captures include full-screen coverage assertions at multiple viewport sizes. No AI video, new pose or commercial animation runtime has been imported.
