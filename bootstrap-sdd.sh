#!/usr/bin/env bash
# ==============================================================================
# SDD Repository Bootstrap Script
# Scaffolds Spec-Driven Development structure, templates, CI gate, and Git hooks.
#
# Usage:
#   ./bootstrap-sdd.sh [target_dir] [--force]
#
# Options:
#   target_dir   Directory to initialize (default: current directory ".")
#   --force      Overwrite existing template/script files
# ==============================================================================
set -euo pipefail

TARGET_DIR="."
FORCE=false

for arg in "$@"; do
  case "$arg" in
    --force|-f)
      FORCE=true
      ;;
    -h|--help)
      sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      TARGET_DIR="$arg"
      ;;
  esac
done

mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

log_info()  { printf '\033[0;34m[INFO]\033[0m  %s\n' "$1"; }
log_ok()    { printf '\033[0;32m[OK]\033[0m    %s\n' "$1"; }
log_skip()  { printf '\033[0;33m[SKIP]\033[0m  %s (already exists; use --force to overwrite)\n' "$1"; }

write_file() {
  local filepath="$1"
  if [[ -f "$filepath" && "$FORCE" != "true" ]]; then
    log_skip "$filepath"
    cat > /dev/null
    return 0
  fi
  mkdir -p "$(dirname "$filepath")"
  cat > "$filepath"
  log_ok "Created $filepath"
}

log_info "Scaffolding Spec-Driven Development structure in $(pwd)"

# ------------------------------------------------------------------------------
# 1. Initialize Git repository if not already initialized
# ------------------------------------------------------------------------------
HAS_GIT=false
if command -v git >/dev/null 2>&1; then
  HAS_GIT=true
  if [[ ! -d ".git" ]]; then
    git init -q
    log_ok "Initialized new Git repository"
  else
    log_info "Existing Git repository detected"
  fi
else
  log_info "git not found in PATH — skipping git init and core.hooksPath wiring"
fi

# ------------------------------------------------------------------------------
# 2. Create directory layout
# ------------------------------------------------------------------------------
mkdir -p \
  .github/workflows \
  .githooks \
  specs/_template \
  specs/active \
  specs/baseline \
  scripts

touch specs/active/.gitkeep specs/baseline/.gitkeep

# ------------------------------------------------------------------------------
# 3. Core SDD Templates
# ------------------------------------------------------------------------------
write_file "CONSTITUTION.md" << 'EOF'
# Project Constitution

> **Rule:** Builder agents MUST NOT modify this file. Any unauthorized change fails review immediately.

## 1. Decision Precedence Hierarchy
When instructions conflict, resolve in this exact order:
1. Security & Data Privacy Invariants (this file)
2. Active `SPEC.md` acceptance criteria
3. Existing codebase conventions
4. Developer prompt convenience

## 2. Architectural Invariants
- **[ARCH-001] MUST:** Keep domain logic isolated from transport, framework, and UI layers.
- **[ARCH-002] MUST:** Fail loudly. Return explicit typed errors; never fail silently.
- **[ARCH-003] MUST:** Treat database migrations as append-only; NEVER edit a committed migration.
- **[ARCH-004] MUST:** Keep public interfaces backward-compatible unless a breaking change is explicitly approved in `SPEC.md`.

## 3. Technology Contracts
- **Runtime / Language:** [Define language version, strict typing flags, e.g., PHP 8.4 strict_types=1 / TypeScript strict:true]
- **Approved Core Stack:** [List approved frameworks, ORMs, and libraries]
- **Dependency Rule:** NEVER introduce a new third-party dependency without explicit justification and human sign-off in `PLAN.md`.

## 4. Prohibited Patterns (Strict Negative Constraints)
- **[SEC-001 | CWE-89] NEVER** construct raw SQL strings; use parameterized queries or the approved query builder.
- **[SEC-002 | CWE-798] NEVER** hardcode credentials, API keys, tokens, or connection strings.
- **[SEC-003] NEVER** swallow exceptions in empty `try/catch` blocks.
- **[SEC-004] NEVER** log PII, secrets, session tokens, or raw `Authorization` headers.
- **[SEC-005] NEVER** disable linters, type checks, or security scanners globally to make a build pass.

## 5. Quality & Verification Gates
- Every `MUST` requirement in `SPEC.md` requires at least one automated positive and negative test.
- All static analysis, strict type checks, and linters MUST pass with zero warnings before PR creation.
EOF

write_file "AGENTS.md" << 'EOF'
# AGENTS.md

## Commands (Run Inside Local / Sandbox Environment)
- **Install:** `[e.g., composer install / npm ci]`
- **Test (Unit):** `[e.g., vendor/bin/phpunit / npm test]`
- **Static Analysis / Typecheck:** `[e.g., vendor/bin/phpstan analyse / npm run typecheck]`
- **Lint / Format:** `[e.g., vendor/bin/ecs check / npm run lint]`
- **New Spec Scaffold:** `./scripts/new-spec.sh <feature-slug>`

## Mandatory SDD Workflow
1. Read `CONSTITUTION.md` before proposing any design or writing any code.
2. Do NOT write implementation code until `specs/active/<feature>/SPEC.md` and `PLAN.md` are marked `Status: APPROVED`.
3. When drafting `PLAN.md`, ALWAYS propose at least **two competing approaches** with concrete trade-offs.
4. Execute strictly one task at a time from `TASKS.md`. Do not bundle unrelated refactors.
5. Before concluding a session, sync `SPEC.md` with any implementation reality that diverged, and report any drift explicitly.

## Anti-Theatre Threshold (When SDD Can Be Skipped)
- **Exempt (Prompt + Regression Test only):** Changes touching <= 3 files, < 1 hour of effort, with ZERO public API, DB schema, auth, or security changes. Requires `[spec-exempt: <reason>]` in the commit message.
- **Full SDD Mandatory:** Anything above that threshold, or any change touching security, billing, permissions, cryptography, or persistent state.

## Repo-Specific Pitfalls
- [Add the 2–3 recurring rules you are tired of repeating in code reviews]
EOF

write_file "specs/_template/SPEC.md" << 'EOF'
# Feature: [Feature Name]
- **Status:** DRAFT | APPROVED | SHIPPED
- **Owner:** [Name]
- **Created:** YYYY-MM-DD

> **Rule:** Behavior and contracts ONLY. Zero technology, framework, or library choices belong in this file.

## 1. Problem & Goal
[1–3 sentences describing the user or system problem and the desired outcome.]

## 2. Explicit Non-Goals (MANDATORY — Minimum 3)
*Explicitly define what will NOT be built to prevent scope creep.*
1. This feature will NOT ...
2. This feature will NOT ...
3. This feature will NOT ...

## 3. Functional Requirements (RFC 2119)
- **[REQ-01]** The system MUST ...
- **[REQ-02]** When [condition], the system MUST ...
- **[REQ-03]** The system MUST NOT ...

## 4. Behavioral Scenarios (Given / When / Then)
### Happy Path
- **Given** [precondition]
- **When** [action]
- **Then** [observable outcome]

### Edge Cases & Failure Modes (MANDATORY)
- **Empty / Malformed Input:** Given ..., When ..., Then ...
- **Timeout / Downstream Failure:** Given ..., When ..., Then ...
- **Unauthorized / Forbidden Access:** Given ..., When ..., Then ...
- **Concurrency / Idempotency:** Given ..., When ..., Then ...

## 5. Data & Interface Contracts
- **Inputs:** [Fields, types, validation constraints]
- **Outputs:** [Return shape, status codes, side effects]
- **Invariants:** [Conditions that must always hold true before and after execution]
EOF

write_file "specs/_template/PLAN.md" << 'EOF'
# Technical Plan: [Feature Name]
- **Status:** DRAFT | APPROVED
- **Spec Reference:** `./SPEC.md`

## 1. Competing Technical Approaches (MANDATORY — Minimum 2)
*Force explicit trade-off analysis before committing to an implementation.*

### Option A: [Approach Name]
- **Architecture:** [Brief description]
- **Pros:**
  - ...
- **Cons / Risks:**
  - ...

### Option B: [Approach Name]
- **Architecture:** [Brief description]
- **Pros:**
  - ...
- **Cons / Risks:**
  - ...

### Decision (Human Sign-Off)
- **Selected Option:** [Option A / Option B]
- **Rationale:** [Why this trade-off wins]

## 2. Blast Radius & Contracts
- **Files to Create / Modify:**
  - `src/...`
- **Database / Schema Changes:** [None or exact migration plan]
- **New Dependencies:** [None — or explicit justification]

## 3. Constitutional Compliance Check
- [ ] Zero violations of `CONSTITUTION.md` security and architectural invariants.
- [ ] Every `MUST` requirement in `SPEC.md` maps to a concrete test strategy.
EOF

write_file "specs/_template/TASKS.md" << 'EOF'
# Execution Tasks: [Feature Name]

> **Rule:** Every task MUST be reviewable in < 10 minutes and revertible in a single atomic commit.

- [ ] **T1 (Tests First):** Write failing unit/contract tests covering `REQ-01` and `REQ-02`.
- [ ] **T2 (Core Implementation):** Implement domain logic / interfaces to pass `T1`.
- [ ] **T3 (Edge Cases & Security):** Implement failure-mode handling and negative tests.
- [ ] **T4 (Verification & Sync):** Run full static analysis + test suite; sync `SPEC.md` to `specs/baseline/<feature>.md` and archive `PLAN.md`/`TASKS.md`.
EOF

write_file ".github/PULL_REQUEST_TEMPLATE.md" << 'EOF'
## Summary
[Brief description of the change and link to the active/baseline spec.]

## SDD Verification Gate
- [ ] `CONSTITUTION.md` invariants verified (no unapproved dependencies, security rules met).
- [ ] `SPEC.md` updated in this same PR to reflect final behavior (or `[spec-exempt: <reason>]` justified for minor patches).
- [ ] Every `MUST` requirement in `SPEC.md` has automated positive and negative test coverage.
- [ ] Completed `SPEC.md` promoted to `specs/baseline/` and spent `PLAN.md` / `TASKS.md` archived (if feature is finished).
EOF

# ------------------------------------------------------------------------------
# 4. Enforcement & Helper Scripts
# ------------------------------------------------------------------------------
write_file "scripts/check-spec-sync.sh" << 'EOF'
#!/usr/bin/env bash
# ==============================================================================
# SDD Spec-Sync Enforcement Gate
# Blocks changes to source directories unless:
#   1. A file under specs/ was updated in the same change set, OR
#   2. A commit message explicitly declares "[spec-exempt: <reason>]".
# Also guards CONSTITUTION.md against accidental/agent edits without
# "[constitution-change: <reason>]".
#
# Usage:
#   ./scripts/check-spec-sync.sh [base_ref]
# ==============================================================================
set -euo pipefail

# Directories treated as application source code (customize for your stack)
SRC_REGEX='^(src|app|lib|pkg|internal|cmd)/'

resolve_base_ref() {
  if [[ -n "${1:-}" ]]; then
    echo "$1"
    return 0
  fi
  for candidate in origin/main origin/master main master; do
    if git rev-parse --verify --quiet "$candidate" >/dev/null 2>&1; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

if ! git rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  echo "[SDD Gate] No commits yet. Skipping check."
  exit 0
fi

BASE_REF=""
if BASE_REF=$(resolve_base_ref "${1:-}"); then
  MERGE_BASE=$(git merge-base "$BASE_REF" HEAD 2>/dev/null || echo "$BASE_REF")
  if [[ "$MERGE_BASE" == "$(git rev-parse HEAD)" ]]; then
    # Comparing a branch directly against itself (e.g., pushing straight to main);
    # fall back to checking the latest commit if a parent exists.
    if git rev-parse --verify --quiet HEAD~1 >/dev/null 2>&1; then
      DIFF_RANGE="HEAD~1..HEAD"
    else
      echo "[SDD Gate] Initial commit detected. Skipping diff check."
      exit 0
    fi
  else
    DIFF_RANGE="${MERGE_BASE}..HEAD"
  fi
else
  if git rev-parse --verify --quiet HEAD~1 >/dev/null 2>&1; then
    DIFF_RANGE="HEAD~1..HEAD"
  else
    echo "[SDD Gate] Initial commit detected. Skipping diff check."
    exit 0
  fi
fi

CHANGED_FILES=$(git diff --name-only "$DIFF_RANGE")
COMMIT_MSGS=$(git log "$DIFF_RANGE" --pretty=%B)

if [[ -z "$CHANGED_FILES" ]]; then
  echo "[SDD Gate] PASS: No file changes detected in $DIFF_RANGE."
  exit 0
fi

# Gate 1: Protect CONSTITUTION.md from silent modification
if echo "$CHANGED_FILES" | grep -qE '^CONSTITUTION\.md$'; then
  if ! echo "$COMMIT_MSGS" | grep -qE '\[constitution-change:[[:space:]]*[^]]+\]'; then
    echo "[SDD Gate] FAIL: CONSTITUTION.md was modified without explicit approval marker."
    echo "           If intentional, include '[constitution-change: <reason>]' in your commit message."
    exit 1
  fi
fi

# Gate 2: Require spec sync when source files change
SRC_CHANGED=$(echo "$CHANGED_FILES" | grep -E "$SRC_REGEX" || true)
SPEC_CHANGED=$(echo "$CHANGED_FILES" | grep -E '^specs/' || true)

if [[ -n "$SRC_CHANGED" && -z "$SPEC_CHANGED" ]]; then
  if echo "$COMMIT_MSGS" | grep -qE '\[spec-exempt:[[:space:]]*[^]]+\]'; then
    echo "[SDD Gate] PASS: Spec exemption declared."
    exit 0
  fi
  echo "[SDD Gate] FAIL: Source files changed without a corresponding update in specs/."
  echo ""
  echo "Changed source files:"
  echo "$SRC_CHANGED" | sed 's/^/  - /'
  echo ""
  echo "Fix this by either:"
  echo "  1. Updating the living spec under specs/active/ or specs/baseline/, OR"
  echo "  2. Adding '[spec-exempt: <short reason>]' to your commit message for minor patches."
  exit 1
fi

echo "[SDD Gate] PASS: Spec sync verified ($DIFF_RANGE)."
EOF

write_file "scripts/new-spec.sh" << 'EOF'
#!/usr/bin/env bash
# Creates a new feature spec workspace under specs/active/<slug>/
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <feature-slug>"
  echo "Example: $0 oauth-token-rotation"
  exit 1
fi

SLUG="$1"
DEST="specs/active/${SLUG}"

if [[ -d "$DEST" ]]; then
  echo "Error: $DEST already exists."
  exit 1
fi

mkdir -p "$DEST"
cp specs/_template/SPEC.md "$DEST/SPEC.md"
cp specs/_template/PLAN.md "$DEST/PLAN.md"
cp specs/_template/TASKS.md "$DEST/TASKS.md"

TODAY=$(date +%Y-%m-%d)
sed -i.bak "s/YYYY-MM-DD/${TODAY}/g" "$DEST/SPEC.md" && rm -f "$DEST/SPEC.md.bak"

echo "Created SDD workspace: $DEST"
echo "Next step: Fill out $DEST/SPEC.md and mark Status: APPROVED before planning."
EOF

# ------------------------------------------------------------------------------
# 5. GitHub Actions CI Gate
# ------------------------------------------------------------------------------
write_file ".github/workflows/spec-gate.yml" << 'EOF'
name: SDD Spec-Sync Gate

on:
  pull_request:
    branches: [ main, master ]

jobs:
  spec-sync:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Verify Spec Sync & Constitution Guard
        run: ./scripts/check-spec-sync.sh "origin/${{ github.base_ref }}"
EOF

# ------------------------------------------------------------------------------
# 6. Versioned Git Pre-Push Hook (.githooks/pre-push)
# ------------------------------------------------------------------------------
write_file ".githooks/pre-push" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
exec "$REPO_ROOT/scripts/check-spec-sync.sh"
EOF

chmod +x scripts/check-spec-sync.sh scripts/new-spec.sh .githooks/pre-push

# Wire Git to use the versioned .githooks directory
if [[ "$HAS_GIT" == "true" ]]; then
  git config core.hooksPath .githooks
  log_ok "Configured git core.hooksPath -> .githooks"
fi

echo ""
log_ok "SDD bootstrap complete!"
echo "Next steps:"
echo "  1. Fill out your tech stack & invariants in CONSTITUTION.md and AGENTS.md."
echo "  2. Commit the baseline SDD scaffolding."
echo "  3. Start your first feature: ./scripts/new-spec.sh <feature-name>"
