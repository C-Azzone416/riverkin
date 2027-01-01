Original Riverkin art derived from the repository's own art authoring script at
commit `1f96405c19624068e732fa98c6f12ce382b87c99`. This game copy removes baked-in
avatars and exports their two cosmetic sprites separately. It retains the revised
far bank and ground-level garden. It does not change `docs/art/`.

Reproduce with `python3 game/art/generate.py` (Python standard library only).
PNG bytes are loaded directly by the game; no prior editor import is required.
Mica wears teal and a straw hat; Brindle wears rose with tied dark hair.
