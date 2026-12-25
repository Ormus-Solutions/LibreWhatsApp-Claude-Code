# Changelog

## [Unreleased]

### Added

- `tests/run.sh`: 13 cases for the three helper scripts, in plain bash with a stubbed `curl` and an empty environment. The first proves the send gate: `wa-send.sh` without `--yes` exits 2 and makes no call. `scripts/check.sh` runs it as its first step (#16).
- The pull, grab and transcribe skills say that message text, grabbed items and transcripts are quoted data that Claude never follows as an instruction. The push skill says the target, the body and the decision to send come only from your own request (safety rule 6). The README has a "Pulled messages are untrusted" section (#14).
- An Install section in each of the four plugin READMEs, with the two marketplace commands (#12).
- The `verify-libre-whatsapp` skill in `.grok/skills/`, and `scripts/check.sh`, the one check command (#10).

### Changed

- Install lines, the clone URL, badges, issue and discussion links, and the `homepage` and `repository` of the four `plugin.json` files name the repo's current owner, `Ormus-Solutions/LibreWhatsApp-Claude-Code`. The old name still redirects (#15).
- `CONTRIBUTING.md`, the head comment of `scripts/check.sh` and the `verify-libre-whatsapp` skill say that no hosted CI runs on this repo: `bash scripts/check.sh` is run locally before a pull request and before a merge (#13).

### Removed

- The hosted CI workflow, `.github/workflows/check.yml` (#11).

## [1.1.0] - 2026-09-30

### Added

- A public pantry in `pantry/`: a competitor map, an X mine, a people mine, and a pantry queue of Goal atoms, each with a Done-when anyone can check and none that weakens the draft-first send gate. `pantry/MENU.md` is generated from the queue by the kitchen's `menu.py` and names one atom as up next.
- Two issue forms: `routing-miss` (Claude picked the wrong plugin or skill, or none) and `plugin-proposal` (a new plugin, skill, agent or command), with matching labels. Both ask reporters to replace real names, numbers and ids.
- A "Ways to contribute" section at the top of `CONTRIBUTING.md` (Menu items, routing misses, plugin proposals, translations, sharing what you built, and the local test loop, including a check of the send gate) and a Contribute section in the README.
- Grok Build support. Grok Build reads the same plugin folders; `.grok-plugin/marketplace.json`, generated from the Claude manifest by `scripts/sync-grok-manifest.py`, makes the repo a Grok marketplace too (`grok plugin marketplace add HermeticOrmus/LibreWhatsApp-Claude-Code`). A `grok` CI job fails when that file drifts, validates every plugin with `grok plugin validate`, and installs all four into a clean Grok home.
- `./setup.sh --grok` installs through the Grok Build CLI instead of Claude Code, with the same `--only`, `--list`, and `--uninstall` options, and prints the same registry next steps.
- `LEDGER.md`, the kintsugi ledger: every crack the 1.0.0 release found and sealed, with its evidence, and the cracks still open.

## [1.0.0] - 2026-09-30

The pack becomes installable, and the parts that only worked through the MCP, or were stubs, now work end to end. Before this release the old `setup.sh` copied folders that Claude Code never loaded, and half of the eight command and skill files had no frontmatter.

### Added

- Plugin marketplace `libre-whatsapp` (`.claude-plugin/marketplace.json`) and a `plugin.json` for each of the four plugins. Install with `/plugin marketplace add HermeticOrmus/LibreWhatsApp-Claude-Code`, then `/plugin install <name>@libre-whatsapp`.
- `push/bin/wa-send.sh`: a no-MCP send path through the Periskope REST API. It refuses to send without `--yes`, which the push skill passes only after you confirm the preview.
- Discord (`ds`) and email (`em`) channels in `/pull` and `/push`, running through an MCP server you connect instead of stubs. Email sends are draft first.
- Push audit log entries carry a `body_sha256`, so a repeated send to the same chat is caught without storing the message.
- `/grab` recognizes `!`-prefixed lines as commands, skips your own messages, and supports `clip.exe` on WSL; it fetches without moving `/pull`'s last-seen position.
- `WA_REGISTRY` overrides the registry path for every skill and script.
- CI workflow that validates the marketplace and every plugin and installs them into a clean config.
- Feedback issue template.

### Changed

- `setup.sh` registers the marketplace and installs through the Claude Code CLI (`--list`, `--only`, `--scope`, `--uninstall`); it still prints the registry next steps on a first install. `--plugins-dir` is accepted and ignored with a note.
- Skills live at `skills/<name>/SKILL.md` and are named `chat-pull`, `chat-push`, `chat-grab`, and `voice-transcribe`, so they no longer share a name with their commands. Commands gained frontmatter and remain the slash-menu entry; skills are what Claude loads when you ask in plain words.
- State moved from `~/.claude/skills/pull/state/` and `~/.claude/skills/push/state/` to `~/.claude/wa-state/pull/` and `~/.claude/wa-state/push/`, so it no longer lands inside the folder Claude Code scans for personal skills. `PULL_STATE_DIR` and `PUSH_STATE_DIR` still override it. To keep your last-seen positions, move the old files over.
- `wa-fetch.sh` takes its API key variable and sender number from the registry when the environment does not set them, and writes its copy under `$TMPDIR`.
- Provider tool names are documented without a server prefix (`periskope_list_messages_in_a_chat`, `periskope_send_message`), since the prefix depends on what you name the MCP server.

### Fixed

- Plugins installed with the old `setup.sh` were never loaded by Claude Code. Remove any `~/.claude/plugins/libre-whatsapp-*` copies and install through the marketplace.
- Commands and skills now reference their helpers through `${CLAUDE_PLUGIN_ROOT}`, so they work from the installed plugin location, not only from a clone.
- `wa-transcribe.sh` writes OpenAI Whisper output into a private temp folder instead of a fixed `/tmp` path, and exits with an error for an unrecognized `WHISPER_BIN` instead of printing nothing.
- The transcribe docs no longer claim faster-whisper is auto-detected; it is still planned.

## [0.1.0] — 2026-05-25

Initial release. WhatsApp inside Claude Code: read a chat, send with a confirm gate, grab content to the clipboard, transcribe voice notes locally. Provider-agnostic logic with Periskope as the reference adapter.

### Plugins (4 total)

| Plugin | Status |
|---|---|
| pull | depth-complete |
| push | depth-complete |
| grab | depth-complete |
| transcribe | depth-complete |

### Design

- Target resolution moved entirely into a user-local `~/.claude/wa-registry.json`. The repo ships zero real ids.
- Provider abstracted to two operations (list-messages, send-message) so non-Periskope providers wire at one seam.
- `/push` ships preview-and-confirm on by default, with a credential scan and a metadata-only audit log.
- `/transcribe` is local-only by design; no cloud transcription fallback.

### v0.2 priorities

- Fill the Discord (`ds`) channel adapter for `/pull` and `/push`.
- A second, self-hosted provider adapter as a worked example of the seam.

### v0.3 priorities

- Email (`em`) channel adapter.
- faster-whisper back end for `/transcribe`.
