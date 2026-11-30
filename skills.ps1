# Skills
# TODO: switch to https://dhruvwill.github.io/skills-cli/ ?
$agents = @(
  "opencode"
  "github-copilot"
  "cursor"
  "codex"
  "antigravity2.0"
  "grok"
  "kilo"
  "claude-code"
)
$skillsByRepo = @{
  "cli/cli"                 = @(
    "gh"
  )
  "cursor/plugins"          = @(
    "architect"
    "arena"
    "attack-the-premise"
    "benchmark-checklist"
    "blast-radius"
    "boundary-discipline"
    "bro"
    "build-the-lever"
    "correct"
    "encode-lessons-in-structure"
    "exhaust-the-design-space"
    "experience-first"
    "explain-the-number"
    "figure-it-out"
    "fix-root-causes"
    "foundational-thinking"
    "github"
    "guard-the-context-window"
    "how"
    "in-your-own-words"
    "interrogate"
    "ketchup"
    "laziness-protocol"
    "make-operations-idempotent"
    "migrate-callers-then-delete-legacy-apis"
    "minimize-reader-load"
    "model-the-domain"
    "never-block-on-the-human"
    "outcome-oriented-execution"
    "playwright"
    "pr-review-canvas"
    "prove-it-works"
    "recall"
    "redesign-from-first-principles"
    "reframe"
    "separate-before-serializing-shared-state"
    "sequence-verifiable-units"
    "sharpen"
    "subtract-before-you-add"
    "swarm"
    "tdd"
    "teach"
    "technical-writing"
    "test-behavior-not-implementation"
    "type-system-discipline"
    "typescript-best-practices"
    "unslop"
    "why"
  )
  "addyosmani/agent-skills" = @(
    "code-review-and-quality"
    "debugging-and-error-recovery"
    "git-workflow-and-versioning"
    "security-and-hardening"
    "test-driven-development"
  )
  "mattpocock/skills"       = @(
    "code-review"
    "codebase-design"
    "diagnosing-bugs"
    "domain-modeling"
    "grill-me"
    "grilling"
    "handoff"
    "improve-codebase-architecture"
    "pr"
    "prototype"
    "research"
    "tdd"
    "teach"
    "to-questionnaire"
    "to-spec"
    "triage"
    "wizard"
    "writing-for-agents"
  )
  "farmage/opencode-skills" = @(
    "api-designer"
    "architecture-designer"
    "cli-developer"
    "code-documenter"
    "code-reviewer"
    "cpp-pro"
    "debugging-wizard"
    "devops-engineer"
    "embedded-systems"
    "feature-forge"
    "java-architect"
    "javascript-pro"
    "kotlin-specialist"
    "legacy-modernizer"
    "monitoring-expert"
    "playwright-expert"
    "python-pro"
    "react-expert"
    "secure-code-guardian"
    "security-reviewer"
    "spec-miner"
    "test-master"
    "the-fool"
  )
}

foreach ($agent in $agents) {
  foreach ($repo in $skillsByRepo.Keys) {
    foreach ($skill in $skillsByRepo[$repo]) {
      Write-Host "Installing '$skill' from '$repo' for agent '$agent'..." -ForegroundColor Cyan
      $installArgs = @($repo, $skill, "--agent", $agent, "--scope", "user", "--force")
      gh skill install @installArgs
    }
  }
}
