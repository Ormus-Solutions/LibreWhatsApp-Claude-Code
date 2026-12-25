#!/usr/bin/env bash
# Tests for the helper scripts: the send gate of wa-send.sh, wa-fetch.sh and wa-transcribe.sh.
# Usage: bash tests/run.sh
# Needs bash, jq and coreutils. No network, no real key, no real number: every case runs with
# an empty environment, HOME and TMPDIR in a scratch folder that is removed on exit, and a stub
# curl first on PATH. The stub records its arguments, keeps what it gets on stdin, and prints a
# fixture. Prints one line per case and a last line "tests: N passed, M failed". Exits 0 when
# every case passes, 1 otherwise.
set -u
cd "$(dirname "$0")/.." || exit 1
ROOT="$PWD"
SEND="$ROOT/plugins/push/bin/wa-send.sh"
FETCH="$ROOT/plugins/pull/bin/wa-fetch.sh"
TRANSCRIBE="$ROOT/plugins/transcribe/bin/wa-transcribe.sh"
REGISTRY="$ROOT/tests/fixtures/registry.json"
MESSAGES="$ROOT/tests/fixtures/messages.json"
SEND_URL="https://api.periskope.app/v1/message/send"
DM="123456789@c.us"
GROUP="123456789012345678@g.us"
SENDER="123456789"

command -v jq >/dev/null || { echo "tests/run.sh: jq is not on PATH" >&2; exit 2; }
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

STUB="$SCRATCH/stub"
mkdir -p "$STUB"
cat > "$STUB/curl" <<'STUB_CURL'
#!/usr/bin/env bash
# Stub curl: one line of arguments per call, stdin kept as the body, a fixture on stdout.
printf '%s\n' "$*" >> "$CURL_CALLS"
cat > "$CURL_BODY"
[[ -n "${CURL_FIXTURE:-}" ]] && cat "$CURL_FIXTURE"
exit 0
STUB_CURL
chmod +x "$STUB/curl"

N=0; PASSED=0; FAILED=0
NAME=""; WHY=""; DIR=""; RC=0

begin() {  # begin <case name>: a fresh HOME and TMPDIR for the case
  N=$((N + 1)); NAME="$1"; WHY=""
  DIR="$SCRATCH/case-$N"
  mkdir -p "$DIR/home" "$DIR/tmp"
}

run() {  # run [VAR=value ...] <command ...>: empty environment, stub curl first on PATH
  env -i PATH="$STUB:$PATH" HOME="$DIR/home" TMPDIR="$DIR/tmp" \
    CURL_CALLS="$DIR/calls" CURL_BODY="$DIR/body" "$@" \
    > "$DIR/out" 2> "$DIR/err" < /dev/null
  RC=$?
}

check() {  # check <what must hold> <command ...>: a case fails with the list of what did not hold
  local what="$1"; shift
  "$@" || WHY="$WHY; $what"
}

end() {
  if [[ -z "$WHY" ]]; then
    PASSED=$((PASSED + 1)); echo "ok $N - $NAME"
  else
    FAILED=$((FAILED + 1)); echo "not ok $N - $NAME, did not hold${WHY/#;/:}"
  fi
}

rc_is() { [[ "$RC" -eq "$1" ]]; }
calls_are() {
  local n=0
  [[ -f "$DIR/calls" ]] && n=$(wc -l < "$DIR/calls")
  [[ "$n" -eq "$1" ]]
}
called_with() { grep -qF -- "$1" "$DIR/calls" 2>/dev/null; }
out_has() { grep -qF -- "$1" "$DIR/out"; }
err_has() { grep -qF -- "$1" "$DIR/err"; }
body_is() {  # body_is <chat id> <message file>: the JSON the stub got on stdin
  jq -e --arg c "$1" --rawfile m "$2" '.chat_id == $c and .message == $m' "$DIR/body" >/dev/null 2>&1
}
message() { printf 'line one\nline two\n' > "$DIR/msg.txt"; }
fake_whisper_cli() {  # a whisper.cpp stand-in that prints one line
  mkdir -p "$DIR/fake"
  printf '#!/usr/bin/env bash\necho "text from whisper-cli"\n' > "$DIR/fake/whisper-cli"
  chmod +x "$DIR/fake/whisper-cli"
}

# wa-send.sh

begin "wa-send.sh refuses to send without --yes"
message
run PERISKOPE_API_KEY=test-key WA_SENDER_PHONE="$SENDER" "$SEND" "$DM" "$DIR/msg.txt"
check "exit 2 (got $RC)" rc_is 2
check "stderr says it refuses" err_has "refusing to send without --yes"
check "no curl call" calls_are 0
end

begin "wa-send.sh --yes posts the chat id and the message once"
message
run PERISKOPE_API_KEY=test-key WA_SENDER_PHONE="$SENDER" "$SEND" "$DM" "$DIR/msg.txt" --yes
check "exit 0 (got $RC)" rc_is 0
check "exactly one curl call" calls_are 1
check "the URL is $SEND_URL" called_with "$SEND_URL"
check "the body holds the chat id and the file's content" body_is "$DM" "$DIR/msg.txt"
end

begin "wa-send.sh --yes takes a group id"
message
run PERISKOPE_API_KEY=test-key WA_SENDER_PHONE="$SENDER" "$SEND" "$GROUP" "$DIR/msg.txt" --yes
check "exit 0 (got $RC)" rc_is 0
check "exactly one curl call" calls_are 1
check "the body holds the group id and the file's content" body_is "$GROUP" "$DIR/msg.txt"
end

begin "wa-send.sh --yes rejects a chat id that is not a WhatsApp id"
message
run PERISKOPE_API_KEY=test-key WA_SENDER_PHONE="$SENDER" "$SEND" "not-a-chat" "$DIR/msg.txt" --yes
check "exit 1 (got $RC)" rc_is 1
check "no curl call" calls_are 0
end

begin "wa-send.sh --yes rejects an empty message file"
: > "$DIR/msg.txt"
run PERISKOPE_API_KEY=test-key WA_SENDER_PHONE="$SENDER" "$SEND" "$DM" "$DIR/msg.txt" --yes
check "exit 1 (got $RC)" rc_is 1
check "no curl call" calls_are 0
end

begin "wa-send.sh --yes stops when the key is not in the environment"
message
run WA_SENDER_PHONE="$SENDER" "$SEND" "$DM" "$DIR/msg.txt" --yes
check "exit 1 (got $RC)" rc_is 1
check "no curl call" calls_are 0
end

# wa-fetch.sh

begin "wa-fetch.sh prints and saves what the API returns"
run WA_REGISTRY="$REGISTRY" WA_TEST_KEY=test-key CURL_FIXTURE="$MESSAGES" "$FETCH" "$DM" 5
check "exit 0 (got $RC)" rc_is 0
check "stdout equals the fixture" cmp -s "$DIR/out" "$MESSAGES"
check "the saved file equals the fixture" cmp -s "$DIR/tmp/wa-123456789_c_us.json" "$MESSAGES"
check "exactly one curl call" calls_are 1
check "x-phone is the registry's number" \
  called_with "x-phone: $(jq -r '.provider.default_sender_phone' "$REGISTRY")"
check "limit=5 is in the URL" called_with "limit=5"
end

begin "wa-fetch.sh stops when the key is not in the environment"
run WA_REGISTRY="$REGISTRY" CURL_FIXTURE="$MESSAGES" "$FETCH" "$DM" 5
check "exit 1 (got $RC)" rc_is 1
check "no curl call" calls_are 0
end

begin "wa-fetch.sh stops when no sender number is set"
run WA_REGISTRY="$DIR/no-registry.json" PERISKOPE_API_KEY=test-key CURL_FIXTURE="$MESSAGES" "$FETCH" "$DM" 5
check "exit 1 (got $RC)" rc_is 1
check "no curl call" calls_are 0
end

# wa-transcribe.sh

begin "wa-transcribe.sh prints what a whisper-cli binary prints"
fake_whisper_cli
: > "$DIR/voice.ogg"
run WHISPER_BIN="$DIR/fake/whisper-cli" "$TRANSCRIBE" "$DIR/voice.ogg"
check "exit 0 (got $RC)" rc_is 0
check "stdout holds the binary's line" out_has "text from whisper-cli"
end

begin "wa-transcribe.sh prints the text file a whisper binary writes"
mkdir -p "$DIR/fake"
cat > "$DIR/fake/whisper" <<'FAKE_WHISPER'
#!/usr/bin/env bash
# Fake OpenAI whisper CLI: writes <basename>.txt into the folder after --output_dir.
audio="$1"; out=""
while [[ $# -gt 0 ]]; do
  [[ "$1" == "--output_dir" ]] && out="$2"
  shift
done
name="$(basename "${audio%.*}")"
echo "text from the txt file" > "$out/$name.txt"
FAKE_WHISPER
chmod +x "$DIR/fake/whisper"
: > "$DIR/voice.ogg"
run WHISPER_BIN="$DIR/fake/whisper" "$TRANSCRIBE" "$DIR/voice.ogg"
check "exit 0 (got $RC)" rc_is 0
check "stdout holds the file's text" out_has "text from the txt file"
end

begin "wa-transcribe.sh rejects a binary it does not know"
: > "$DIR/voice.ogg"
run WHISPER_BIN=/bin/true "$TRANSCRIBE" "$DIR/voice.ogg"
check "exit 1 (got $RC)" rc_is 1
check "stderr says the binary is unrecognized" err_has "unrecognized Whisper binary"
end

begin "wa-transcribe.sh stops when the audio file is missing"
fake_whisper_cli
run WHISPER_BIN="$DIR/fake/whisper-cli" "$TRANSCRIBE" "$DIR/missing.ogg"
check "exit 1 (got $RC)" rc_is 1
check "stderr says no such file" err_has "no such file"
check "stdout is empty" test ! -s "$DIR/out"
end

echo "tests: $PASSED passed, $FAILED failed"
[[ "$FAILED" -eq 0 ]]
