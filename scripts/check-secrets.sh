#!/usr/bin/env bash
# scripts/check-secrets.sh — search every commit of every branch for any value
# stored in local .env* files (excluding .env.example), in plain text and base64.
# Prints variable names and commit hashes only — never prints secret values.
set -euo pipefail

shopt -s nullglob
env_files=(.env .env.*)

checked=0
found=0

for file in "${env_files[@]}"; do
  [ -f "$file" ] || continue
  [ "$file" = ".env.example" ] && continue

  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" != *=* ]] && continue

    key="${line%%=*}"
    val="${line#*=}"
    val="${val#\"}"
    val="${val%\"}"
    val="${val#\'}"
    val="${val%\'}"
    [ -z "$val" ] && continue

    checked=$((checked + 1))
    b64="$(printf '%s' "$val" | base64 | tr -d '\n')"

    commits="$(
      {
        git log --all -S "$val" --format=%h
        git log --all -S "$b64" --format=%h
      } | awk 'NF && !seen[$0]++' | tr '\n' ' ' | sed 's/ $//'
    )"

    if [ -n "$commits" ]; then
      echo "FOUND ${key} from ${file} is in commit(s): ${commits}"
      found=1
    fi
  done < "$file"
done

if [ "$checked" -eq 0 ]; then
  echo "error: no values found in local .env files" >&2
  exit 2
fi

if [ "$found" -ne 0 ]; then
  exit 1
fi

echo "clean: checked ${checked} value(s) across all commits and branches; none found in Git history"
exit 0
