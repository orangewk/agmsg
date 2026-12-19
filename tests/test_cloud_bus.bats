#!/usr/bin/env bats
# scripts/cloud/bus.py: sqlite-free bus client for turn-driven cloud agents.

setup() {
  command -v python3 >/dev/null || skip "python3 not installed"
  BUSPY="$BATS_TEST_DIRNAME/../scripts/cloud/bus.py"
  T="$(mktemp -d)"
  git init -q --bare -b main "$T/bus.git"
  git clone -q "$T/bus.git" "$T/seed" 2>/dev/null
  git -C "$T/seed" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
  git -C "$T/seed" push -q origin main
  for d in a b; do
    git clone -q "$T/bus.git" "$T/$d"
    git -C "$T/$d" config user.email t@t
    git -C "$T/$d" config user.name t
  done
}

teardown() { rm -rf "$T"; }

@test "send writes a message_sent line in the env's writer file with fork fields" {
  run python3 "$BUSPY" "$T/a" send home omi ro "hello" --env omi-cloud
  [ "$status" -eq 0 ]
  f=$(ls "$T/a/events/home/"omi-cloud.*.jsonl)
  run python3 -c 'import json,sys; e=json.loads(open(sys.argv[1]).readline()); print(e["type"], e["from"], e["to"], e["body"], e["env"], bool(e["created_at"]), e["id"][14])' "$f"
  [ "$output" = "message_sent omi ro hello omi-cloud True 7" ]
}

@test "round trip through the bus with sync, inbox and mark-read" {
  python3 "$BUSPY" "$T/a" send home omi ro "hi ro" --env omi-cloud
  python3 "$BUSPY" "$T/a" sync
  python3 "$BUSPY" "$T/b" sync
  run python3 "$BUSPY" "$T/b" inbox home ro --env ro-cloud
  [[ "$output" == *"omi -> ro: hi ro"* ]]
  run python3 "$BUSPY" "$T/b" mark-read home ro --env ro-cloud
  [ "$output" = "marked 1 read" ]
  run python3 "$BUSPY" "$T/b" inbox home ro --env ro-cloud
  [ "$output" = "(no unread)" ]
}

@test "two writers that sync in either order both land" {
  python3 "$BUSPY" "$T/a" send home omi ro "x" --env omi-cloud
  python3 "$BUSPY" "$T/b" send home ro omi "y" --env ro-cloud
  python3 "$BUSPY" "$T/a" sync
  python3 "$BUSPY" "$T/b" sync
  python3 "$BUSPY" "$T/a" sync
  run python3 "$BUSPY" "$T/a" read home
  [[ "$output" == *"omi -> ro: x"* ]]
  [[ "$output" == *"ro -> omi: y"* ]]
}

@test "rejects names that could escape the events directory" {
  run python3 "$BUSPY" "$T/a" send ../x omi ro hi --env e
  [ "$status" -ne 0 ]
  run python3 "$BUSPY" "$T/a" send home omi ro hi --env ../e
  [ "$status" -ne 0 ]
  [ ! -e "$T/a/events/home" ]
}

@test "send requires --env" {
  run python3 "$BUSPY" "$T/a" send home omi ro hi
  [ "$status" -ne 0 ]
}
