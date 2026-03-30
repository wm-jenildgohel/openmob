#!/usr/bin/env bash
set -euo pipefail

output=""
tag=""
notes_file=""
prepend=false
all_tags=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --output)
      output="$2"
      shift 2
      ;;
    --tag)
      tag="$2"
      shift 2
      ;;
    --notes-file)
      notes_file="$2"
      shift 2
      ;;
    --prepend)
      prepend=true
      shift
      ;;
    --all-tags)
      all_tags=true
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$output" ]]; then
  output="CHANGELOG.md"
fi

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "Must run inside a git repository" >&2
  exit 1
fi

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

append_bullet() {
  local array_name="$1"
  local message="$2"
  if [[ -n "$message" ]]; then
    eval "$array_name+=(\"\$message\")"
  fi
}

render_section() {
  local current_ref="$1"
  local previous_ref="${2:-}"
  local effective_ref="$current_ref"

  if ! git rev-parse --verify "$current_ref" >/dev/null 2>&1; then
    effective_ref="HEAD"
  fi

  local range="$effective_ref"
  if [[ -n "$previous_ref" ]]; then
    range="${previous_ref}..${effective_ref}"
  fi

  local release_date
  release_date="$(git log -1 --format=%cs "$effective_ref")"

  local -a features=()
  local -a fixes=()
  local -a docs=()
  local -a refactors=()
  local -a performance=()
  local -a chores=()
  local -a other=()

  local feat_re='^feat(\([^)]*\))?!?:[[:space:]]*(.+)$'
  local fix_re='^fix(\([^)]*\))?!?:[[:space:]]*(.+)$'
  local docs_re='^docs(\([^)]*\))?!?:[[:space:]]*(.+)$'
  local refactor_re='^refactor(\([^)]*\))?!?:[[:space:]]*(.+)$'
  local perf_re='^perf(\([^)]*\))?!?:[[:space:]]*(.+)$'
  local chore_re='^chore(\([^)]*\))?!?:[[:space:]]*(.+)$'

  while IFS= read -r subject; do
    [[ -z "$subject" ]] && continue
    if [[ "$subject" =~ ^chore:\ bump\ version\ to\  ]]; then
      continue
    fi

    local message=""
    if [[ "$subject" =~ $feat_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet features "$message"
    elif [[ "$subject" =~ $fix_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet fixes "$message"
    elif [[ "$subject" =~ $docs_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet docs "$message"
    elif [[ "$subject" =~ $refactor_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet refactors "$message"
    elif [[ "$subject" =~ $perf_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet performance "$message"
    elif [[ "$subject" =~ $chore_re ]]; then
      message="$(trim "${BASH_REMATCH[2]}")"
      append_bullet chores "$message"
    else
      append_bullet other "$subject"
    fi
  done < <(git log --format=%s "$range")

  {
    printf '## [%s] - %s\n\n' "$current_ref" "$release_date"

    if [[ ${#features[@]} -gt 0 ]]; then
      printf '### Added\n\n'
      for item in "${features[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi

    if [[ ${#fixes[@]} -gt 0 ]]; then
      printf '### Fixed\n\n'
      for item in "${fixes[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi

    if [[ ${#refactors[@]} -gt 0 || ${#performance[@]} -gt 0 ]]; then
      printf '### Improved\n\n'
      for item in "${refactors[@]}"; do
        printf -- '- %s\n' "$item"
      done
      for item in "${performance[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi

    if [[ ${#docs[@]} -gt 0 ]]; then
      printf '### Docs\n\n'
      for item in "${docs[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi

    if [[ ${#chores[@]} -gt 0 ]]; then
      printf '### Maintenance\n\n'
      for item in "${chores[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi

    if [[ ${#other[@]} -gt 0 ]]; then
      printf '### Other\n\n'
      for item in "${other[@]}"; do
        printf -- '- %s\n' "$item"
      done
      printf '\n'
    fi
  }
}

render_full_history() {
  local tmp
  tmp="$(mktemp)"
  {
    printf '# Changelog\n\n'
    printf 'All notable changes to OpenMob are documented here.\n\n'
  } > "$tmp"

  mapfile -t tags < <(git tag --list 'v*' --sort=-version:refname)
  if [[ ${#tags[@]} -eq 0 ]]; then
    mv "$tmp" "$output"
    return
  fi

  for ((i=0; i<${#tags[@]}; i++)); do
    current="${tags[$i]}"
    previous=""
    if (( i + 1 < ${#tags[@]} )); then
      previous="${tags[$((i + 1))]}"
    fi
    render_section "$current" "$previous" >> "$tmp"
  done

  mv "$tmp" "$output"
}

render_single_release() {
  if [[ -z "$tag" ]]; then
    echo "--tag is required unless --all-tags is used" >&2
    exit 1
  fi

  local previous_tag=""
  previous_tag="$(git tag --list 'v*' --sort=-version:refname | grep -Fxv "$tag" | head -n1 || true)"

  local section_file
  section_file="$(mktemp)"
  render_section "$tag" "$previous_tag" > "$section_file"

  if [[ -n "$notes_file" ]]; then
    cp "$section_file" "$notes_file"
  fi

  if [[ "$prepend" == true ]]; then
    local tmp
    tmp="$(mktemp)"
    {
      if [[ -f "$output" ]]; then
        cat "$output"
      else
        printf '# Changelog\n\nAll notable changes to OpenMob are documented here.\n\n'
      fi
    } > "$tmp"

    {
      printf '# Changelog\n\nAll notable changes to OpenMob are documented here.\n\n'
      cat "$section_file"
      if [[ -f "$output" ]]; then
        tail -n +5 "$tmp"
      fi
    } > "$output"
  fi
}

if [[ "$all_tags" == true ]]; then
  render_full_history
else
  render_single_release
fi
