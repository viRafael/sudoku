#!/usr/bin/env bash
# Formatação, análise e todos os testes, em paralelo. Sai com erro se qualquer
# um falhar, inclusive por um aviso da análise.
#
#   tool/check.sh [pasta]
set -u
cd "${1:-$(dirname "$0")/..}" || exit 1
command -v flutter >/dev/null || { echo 'flutter não está no PATH' >&2; exit 1; }
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT

flutter pub get --offline >"$logs/pub" 2>&1 || flutter pub get >"$logs/pub" 2>&1 ||
  { cat "$logs/pub"; exit 1; }

names=() pids=()
run() { # nome, pasta, comando…
  local name="$1" dir="$2"
  shift 2
  (cd "$dir" && "$@") >"$logs/$name" 2>&1 &
  names+=("$name")
  pids+=("$!")
}
run formato . dart format --output=none --set-exit-if-changed .
run análise . flutter analyze --fatal-infos --no-pub
run app . flutter test --no-pub
run motor packages/sudoku_engine dart test

status=0
for i in "${!names[@]}"; do
  if wait "${pids[$i]}"; then
    echo "ok      ${names[$i]}: $(grep -v '^$' "$logs/${names[$i]}" | tail -1)"
  else
    status=1
    echo "FALHOU  ${names[$i]}"
    if ! grep -E '\[E\]|^ *(info|warning|error) |^Changed' "$logs/${names[$i]}" | head -20; then
      tail -20 "$logs/${names[$i]}"
    fi
  fi
done
exit "$status"
