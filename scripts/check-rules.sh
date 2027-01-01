#!/usr/bin/env bash
# Validate the path-scoped rule tier under .ai/rules/.
#
# A rule is a Markdown file with `name` + `globs` frontmatter, living at
#
#   .ai/rules/base/<name>.md      — loaded by every stack
#   .ai/rules/<stack>/<name>.md   — loaded by that stack only
#
# and `<stack>` must name a real overlay (.ai/stacks/<stack>.md), otherwise the
# sync skill would silently never install the rule. A rule without a glob is
# invalid by construction: unscoped content belongs in base-instructions.md or
# in the overlay, not here.
#
# A section in base or an overlay that handed its body to a rule keeps its
# heading and carries a pointer line naming the rule and the globs that trigger
# it. Those globs are a hand-written copy of the rule's frontmatter, so they are
# cross-checked here too — see "Pointer consistency" below.
#
# Line endings are normalised before parsing, so a rule authored on Windows is
# judged on its content rather than on its \r bytes.
#
# Usage: check-rules.sh [ROOT]        ROOT defaults to the repo root.
# Exit:  0 ok · 1 validation failure · 2 usage error
set -euo pipefail
IFS=$'\n\t'

usage() {
    printf 'usage: %s [ROOT]\n' "${0##*/}" >&2
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 2
fi

if [[ "$#" -gt 1 ]]; then
    printf 'ERROR: too many arguments\n' >&2
    usage
    exit 2
fi

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

if [[ ! -d "$ROOT" ]]; then
    printf 'ERROR: %s: not a directory\n' "$ROOT" >&2
    usage
    exit 2
fi

RULES_DIR="$ROOT/.ai/rules"

if [[ ! -d "$RULES_DIR" ]]; then
    echo "No rules — skipping."
    exit 0
fi

# A glob list is a non-empty YAML flow sequence of quoted strings:
#   ["**/*.sh"]   or   [".github/workflows/**", ".github/actions/**"]
# `[]` deliberately does not match — see the header.
GLOBS_RE='^\[ *".+" *(, *".+" *)*\]$'

violations=0

fail() {
    # fail <path-relative-to-root> <reason>
    printf 'ERROR: %s: %s\n' "$1" "$2" >&2
    violations=$((violations + 1))
}

# extract_spans <delimiter> <text>
#
# Echo the content of every <delimiter>…<delimiter> span in <text>, in order,
# each followed by a '|'. Used to canonicalise both a frontmatter glob list
# (delimiter: `"`) and a pointer line's code spans (delimiter: '`') into the
# same comparable string.
extract_spans() {
    local delim="$1" rest="$2" out=""
    while [[ "$rest" == *"$delim"*"$delim"* ]]; do
        rest="${rest#*"$delim"}"
        out+="${rest%%"$delim"*}|"
        rest="${rest#*"$delim"}"
    done
    printf '%s' "$out"
}

# Render a canonicalised glob string for humans: "a|b|" -> "a, b".
format_globs() {
    local globs="${1%|}"
    printf '%s' "${globs//|/, }"
}

# Names already seen, keyed by name, valued by the folder that claimed it.
declare -A base_names=()

# Canonicalised globs of every rule that validated, keyed by "<folder>/<name>".
declare -A rule_globs=()

mapfile -t rule_files < <(find "$RULES_DIR" -type f -name '*.md' | sort)

# Base rules first, so that a stack rule colliding with a base name is reported
# against the stack file — the one that has to be renamed or removed.
for pass in base stack; do
    for file in "${rule_files[@]:-}"; do
        [[ -n "$file" ]] || continue

        rel="${file#"$ROOT"/}"
        stem="$(basename "$file" .md)"
        folder="$(basename "$(dirname "$file")")"

        # Reject anything that is not exactly .ai/rules/<folder>/<name>.md —
        # a rule dropped straight into .ai/rules/ or nested a level deeper
        # would be invisible to the sync skill's two-folder model.
        if [[ "$rel" != ".ai/rules/$folder/$stem.md" ]]; then
            [[ "$pass" == base ]] || continue
            fail "$rel" "not at .ai/rules/<base|stack>/<name>.md"
            continue
        fi

        if [[ "$folder" == base ]]; then
            [[ "$pass" == base ]] || continue
        else
            [[ "$pass" == stack ]] || continue
            if [[ ! -f "$ROOT/.ai/stacks/$folder.md" ]]; then
                fail "$rel" "rule folder '$folder' has no .ai/stacks/$folder.md overlay"
                continue
            fi
        fi

        mapfile -t lines < <(tr -d '\r' < "$file")

        if [[ "${#lines[@]}" -eq 0 || "${lines[0]}" != "---" ]]; then
            fail "$rel" "no YAML frontmatter — must start with a '---' line"
            continue
        fi

        # Frontmatter is everything between the first two '---' lines.
        close=0
        for ((i = 1; i < ${#lines[@]}; i++)); do
            if [[ "${lines[i]}" == "---" ]]; then
                close="$i"
                break
            fi
        done

        if [[ "$close" -eq 0 ]]; then
            fail "$rel" "unterminated YAML frontmatter — no closing '---' line"
            continue
        fi

        name=""
        globs=""
        for ((i = 1; i < close; i++)); do
            case "${lines[i]}" in
                name:*)  name="${lines[i]#name:}" ;;
                globs:*) globs="${lines[i]#globs:}" ;;
            esac
        done
        # Trim the surrounding whitespace YAML allows after the colon.
        name="${name#"${name%%[![:space:]]*}"}"
        name="${name%"${name##*[![:space:]]}"}"
        globs="${globs#"${globs%%[![:space:]]*}"}"
        globs="${globs%"${globs##*[![:space:]]}"}"

        ok=1

        if [[ -z "$name" ]]; then
            fail "$rel" "frontmatter has no 'name' key"
            ok=0
        elif [[ "$name" != "$stem" ]]; then
            fail "$rel" "frontmatter name '$name' does not match the filename stem '$stem'"
            ok=0
        fi

        if [[ -z "$globs" ]]; then
            fail "$rel" "frontmatter has no 'globs' key — a rule without a glob belongs in base or the overlay"
            ok=0
        elif [[ ! "$globs" =~ $GLOBS_RE ]]; then
            fail "$rel" "globs must be a non-empty list of quoted patterns, e.g. globs: [\"**/*.sh\"] — got: $globs"
            ok=0
        fi

        [[ "$ok" -eq 1 ]] || continue

        rule_globs["$folder/$name"]="$(extract_spans '"' "$globs")"

        if [[ "$folder" == base ]]; then
            base_names["$name"]="$rel"
        elif [[ -n "${base_names[$name]:-}" ]]; then
            fail "$rel" "duplicate rule name '$name' — already defined by ${base_names[$name]}"
        fi
    done
done

# --- Pointer consistency ----------------------------------------------------
#
# A section whose body moved into a rule keeps its heading and carries
#
#   Auto-loaded for `<glob>`, `<glob>` — see `.claude/rules/<name>.md` (Copilot: `.github/instructions/<name>.instructions.md`).
#
# The globs there are typed by hand, so editing a rule's frontmatter later would
# otherwise leave the pointer quoting globs the rule no longer has — and a
# renamed rule would leave the pointer naming a file sync never installs.
# Neither fails anything today, hence this check.
#
# Pointers are optional: a rule that was never an inline section needs none, and
# requiring one would spend assembled-CLAUDE.md bytes on every new rule, which is
# the cost the rule tier exists to avoid. A pointer that *is* present must name a
# real rule and quote that rule's current globs.
#
# Scanned: base, the published flat overlays, and the hand-maintained Option B
# renderings under `.ai/examples/<stack>/`. The renderings carry their own copy
# of every pointer, so leaving them out would let a rule's globs drift away from
# three consumer-facing files with nothing flagging it. A pointer authored in
# `_partials/` or `_layers/` reaches consumers through the generated
# `.ai/stacks/dotnet-*.md`, which is scanned — so it is still covered, but the
# diagnostic names the generated file, and the fix belongs in the source.
#
# An example's scope is its folder name, so `.ai/examples/dotnet-blazor/*.md`
# resolves pointers against `.ai/rules/dotnet-blazor/` then `.ai/rules/base/`,
# exactly as the `dotnet-blazor` overlay does.

# shellcheck disable=SC2016  # the backticks are Markdown code-span delimiters, not a subshell
POINTER_RE='`\.claude/rules/([A-Za-z0-9._-]+)\.md`'

# scan_dir <dir> <depth-args...>
#
# List the Markdown files <dir> holds at the given depth, sorted. An absent
# directory yields nothing and is not an error — under `pipefail` a failing
# `find` would otherwise abort the whole collecting subshell, silently dropping
# every later directory from the scan set.
scan_dir() {
    local dir="$1"
    shift
    [[ -d "$dir" ]] || return 0
    find "$dir" "$@" -type f -name '*.md' | sort
}

mapfile -t pointer_files < <(
    printf '%s\n' "$ROOT/.ai/base-instructions.md"
    scan_dir "$ROOT/.ai/stacks" -maxdepth 1
    scan_dir "$ROOT/.ai/examples" -mindepth 2 -maxdepth 2
)

for file in "${pointer_files[@]:-}"; do
    [[ -f "$file" ]] || continue

    rel="${file#"$ROOT"/}"
    case "$rel" in
        .ai/base-instructions.md) scope=base ;;
        .ai/examples/*)           scope="$(basename "$(dirname "$file")")" ;;
        *)                        scope="$(basename "$file" .md)" ;;
    esac

    lineno=0
    while IFS= read -r line; do
        lineno=$((lineno + 1))

        [[ "$line" =~ $POINTER_RE ]] || continue
        name="${BASH_REMATCH[1]}"
        where="$rel:$lineno"

        # An overlay may point at one of its own rules or at a base rule, since
        # base rules load for every stack. base points only at base rules.
        target=""
        for folder in "$scope" base; do
            if [[ -n "${rule_globs[$folder/$name]:-}" ]]; then
                target="$folder/$name"
                break
            fi
        done

        if [[ -z "$target" ]]; then
            fail "$where" "pointer names '.claude/rules/$name.md', but no valid rule exists at .ai/rules/$scope/$name.md or .ai/rules/base/$name.md"
            continue
        fi

        copilot="\`.github/instructions/$name.instructions.md\`"
        if [[ "$line" != *"$copilot"* ]]; then
            fail "$where" "pointer for '$name' does not name its Copilot install path $copilot"
        fi

        if [[ "$line" != *"— see "* ]]; then
            fail "$where" "pointer for '$name' is not in the canonical 'Auto-loaded for <globs> — see <path>' form"
            continue
        fi

        # The globs are the code spans in front of the ' — see ' separator.
        want="${rule_globs[$target]}"
        got="$(extract_spans '`' "${line%%— see*}")"

        if [[ "$got" != "$want" ]]; then
            fail "$where" "pointer globs ($(format_globs "$got")) do not match .ai/rules/$target.md globs ($(format_globs "$want"))"
        fi
    done < <(tr -d '\r' < "$file")
done

if [[ "$violations" -gt 0 ]]; then
    printf '%s rule violation(s) found.\n' "$violations" >&2
    exit 1
fi

printf 'Validated %s rule file(s).\n' "${#rule_files[@]}"
