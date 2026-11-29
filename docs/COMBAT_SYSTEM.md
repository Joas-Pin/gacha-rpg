# Auto-battle design (v0.0.2)
Player decisions happen before battle: select four unique heroes, their slots and prototype levels 1–5. Slots 1–2 are frontline; slots 3–4 are rear. Both teams act automatically in descending speed order every round (slot/index breaks ties). Basic attacks generate 1 energy; at 2 energy a hero automatically uses its Ultimate. Supports conserve Ultimate when no living ally is injured.
- Attacker: double attack power against priority target.
- Assassin: bypasses front protection and attacks the lowest-HP opponent, with double attack power on Ultimate.
- Guardian: shields living allies (2x own defense, no stacking).
- Mage: damage to all living enemies at 1.2x attack.
- Support: heals the ally with lowest HP ratio, up to 2x own attack.
Normal targeting prioritizes living frontline, then lowest current HP. Shields absorb damage before HP. Damage is at least 1 before shields. Levels scale base HP/ATK/DEF by 10% per level after 1, not speed.
Solar: 2 members +10% ATK, 4 +20% ATK; Lunar: 2 members +10% DEF, 4 +20% DEF. Buffs apply only to members of that faction, fixed at battle start, rounded up. Enemy rules are identical. Round 50 ends in draw if both teams survive.
The enemy composition is fixed at level 1 for this prototype. No random outcomes yet; same formation and levels reproduce the same combat. Levels are sandbox controls, not a progression system. No paid gacha or persistence.
All numbers, names, roles and faction names are provisional. Distinct per-hero Ultimate effects and richer synergies will follow after playtest.
