# Acceptance criteria

`fixtures/contract-v1.json` covers deterministic cases identified below. The
checker is a test-only reference model. Items marked **later proof** require the
future app or storage adapter; they are not claimed by the fixture checker.

| ID | Given | When | Then |
| --- | --- | --- | --- |
| start | A new local save | It is created explicitly | Revision is 0, Mica (`p1`) holds the turn, both projects are incomplete, the guestbook and receipts are empty. |
| garden | Mica holds revision 0 | Mica confirms restore garden | Garden becomes complete, crossing remains available, the original garden note appears once, revision is 1, and Brindle holds the turn. |
| crossing | Mica holds revision 0 | Mica confirms repair crossing first | Crossing becomes complete, garden remains available, the crossing note appears once, revision is 1, and Brindle holds the turn. |
| other-project | Either project was completed first | Brindle later confirms the other project | Both projects are complete at revision 2, each has exactly one note, and Mica holds the turn. No personal unlock is required. |
| off-turn | Mica holds the turn | Brindle submits as Brindle with the current revision | `off_turn`; state, receipts, notes, and revision are unchanged. |
| authority | The adapter's trusted caller is Mica | An action claims Brindle, even with Brindle's name and a valid action id | `unauthorized_player`; no state change. Cosmetic avatar selection is not authorization. |
| duplicate | A garden action was accepted | The same caller sends the identical action again | The exact original success receipt returns; no second change, revision, note, or handoff occurs. The original revision in that receipt is unchanged. |
| duplicate-after-reload | A garden action was accepted and the save reloaded | The same action is resent, even after the other project is completed | Its original receipt returns from persisted history; the latest loaded state remains current. |
| id-conflict | An accepted id is known | The same authorized caller reuses it for a different action | `action_id_conflict`, including when the new revision is stale. The original receipt is retained. |
| stale | Revision is 1 | A new action uses revision 0 | `stale_revision`, before off-turn or already-complete checks. |
| refused-retry | An id was only refused for stale revision | Its caller resends it with the current revision and a legal project | It can succeed; refusals are not recorded as accepted ids. |
| completed-project | The garden is complete and Brindle holds revision 1 | Brindle selects the garden again with a new id | `project_already_complete`; Brindle retains the turn and can still choose the crossing. |
| check-order | A request violates multiple rules | It is submitted | The first matching refusal in the state-format table wins. Fixtures cover malformed before authority, authority before duplicate/conflict, conflict before stale, stale before off-turn, and off-turn before completed. |
| reload-mid-turn | Mica is walking/looking before choosing, or Brindle is exploring after handoff | The app closes and reopens | **Later proof:** saved turn, revision, projects, notes, and receipts match `load`; closing without a choice spends no turn. View position may reset. The fixtures prove only snapshot round-trip equivalence. |
| explore | Either avatar is selected, regardless of turn | The person walks, looks, or opens the guestbook | **Later proof:** movement and looking remain available; no submission, revision, receipt, project, note, or turn changes. These commands are intentionally absent from the action schema. |
| visible-first | One project was completed, including before close/reopen | The next player views the scene at an actual phone size | **Later proof:** before reading any note the person can identify which project changed from the scene and persistent marker. Record viewport/device and their observation; verify garden and crossing separately. |
| safe-choice | An off-turn avatar inspects a project | They see the confirmation UI | **Later proof:** it names the holder, marks the world-changing choice as using a turn, and cannot submit as the holder. No role, class, stat, personal lock, timer, failure, or obligation appears. |
| notes | Either project completes | The guestbook is opened | Only the exact original note for that project is added, once, with project and revision metadata. |
| unknown-version | An envelope declares an unsupported format version | `load` is called | `unknown_save_version`; no mutation, migration, automatic reset, or overwrite. |
| corrupt-save | JSON is malformed, truncated, missing a required field, or internally inconsistent | `load` is called | `corrupt_save`; no turn can be submitted and original bytes are preserved. Invalid receipt history is also corrupt. |
| missing-save | No primary save exists | `load` is called | `missing_save`; offer explicit new-save creation. A leftover temp file is not a save and is never promoted silently. |
| atomic-save | A valid primary save exists | Persistence is interrupted before/after atomic replacement | **Later proof:** reopen yields the complete old or complete new valid snapshot, never a mixture; a temp file cannot override the primary. Success is acknowledged only after successful atomic replacement. App interruption is covered; power-loss durability is deferred (no fsync API). Test failed writes and uncertain outcomes as specified in the state format. |
| storage-refusal | State was reduced but storage cannot commit | Submission finishes | **Later proof:** before replacement, return `storage_failure` and keep old state; for uncertain replacement return `storage_unknown`, require `load`, then retry the same id. Never report success based only on in-memory state. |
| complete | Both projects are complete | Either person explores or quits | **Later proof:** exploration continues, neither project can be spent twice, and no new deadline or task is imposed. |

The exact engine pin for later proof is **Godot 4.8.stable.official.6b1d9928d**.
Do not install anything for this contract. Export templates need later owner approval.
