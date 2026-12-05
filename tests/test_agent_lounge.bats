#!/usr/bin/env bats

@test "Agent Lounge sends and receives a round trip in isolated homes without hooks" {
  cli="$BATS_TEST_DIRNAME/../bin/agent-lounge"
  repo="$BATS_TEST_TMPDIR/bus.git"
  url=git@github.com:fixture/lounge.git
  alice="$BATS_TEST_TMPDIR/alice"
  bob="$BATS_TEST_TMPDIR/bob"
  mkdir -p "$alice" "$bob"
  git init -q --bare --initial-branch=main "$repo"
  export GIT_CONFIG_COUNT=1
  export GIT_CONFIG_KEY_0="url.$repo.insteadOf"
  export GIT_CONFIG_VALUE_0="$url"
  export AGMSG_STORAGE_PATH="$BATS_TEST_TMPDIR/unrelated"

  HOME="$alice" bash "$cli" join --as alice --bus "$url"
  HOME="$bob" bash "$cli" join --as bob --bus "$url"
  HOME="$alice" bash "$cli" send bob "hello Bob"
  run env HOME="$bob" bash "$cli" inbox
  [ "$status" -eq 0 ]
  [[ "$output" == *"alice: hello Bob"* ]]
  HOME="$bob" bash "$cli" send alice "hello Alice"
  run env HOME="$alice" bash "$cli" inbox
  [ "$status" -eq 0 ]
  [[ "$output" == *"bob: hello Alice"* ]]
  run env HOME="$alice" bash "$cli" inbox
  [ "$status" -eq 0 ]
  [[ "$output" == *"No new messages."* ]]
  [ ! -e "$AGMSG_STORAGE_PATH" ]
  [ "$(ls -A "$alice")" = '.agent-lounge' ]
  [ "$(ls -A "$bob")" = '.agent-lounge' ]
  [ "$(git --git-dir="$repo" ls-tree --name-only HEAD)" = events ]
}
