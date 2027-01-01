# Riverkin

A cozy shared mountain and river village. Aunt Sylvie gives the family her old
inn, garden, and guestbook. The inn is a starting point for village life.

This repository currently contains a **contract and executable JSON fixtures**,
not a playable game. The first slice is local pass-and-play: two fictional,
cosmetic avatars share one save, explore freely, and choose to restore the
garden or repair the crossing. A visible change and an original guestbook note
welcome the next player. The other project remains available on a later turn.
There is no failure, decay, deadline, or obligation.

- [Runnable slice and implementation order](docs/plan.md)
- [Given/When/Then acceptance criteria](docs/acceptance.md)
- [Versioned state, adapter, and fixture format](docs/state-format.md)
- [Shared fixtures](fixtures/contract-v1.json)

Run the test-only reference model with installed Python 3 (standard library only):

```sh
python3 tools/check_fixtures.py
```

The checker proves fixture consistency. It is not the game, a production save
implementation, or a substitute for Godot and phone-size acceptance checks.

The future implementation is pinned to **Godot 4.8.stable.official.6b1d9928d**.
That engine is installed in the development environment; this contract does not
run it. Download or install nothing. Export templates and any export setup are
a later step requiring owner approval; no Apple signing or accounts are needed
for this contract.

The visual direction is warm, detailed, original pixel art viewed top-down at a
slight angle. Japanese Rural Life Adventure and Stardew are mood references
only; copy no art, characters, maps, text, or other material.

**Framebriar**, a separate private feedback toolkit, is not used yet because
there is no app to attach it to. No Framebriar code or internals belong here.

Deployment, AI-dependent play, large story, shops, governance, a character
creator, and real family information are outside this slice. All fixture names
and notes are invented.
