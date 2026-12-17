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
    "benchmark-checklist"
    "blast-radius"
    "bro"
    "correct"
    "figure-it-out"
    "how"
    "in-your-own-words"
    "interrogate"
    "ketchup"
    "pr-review-canvas"
    "principle-attack-the-premise"
    "principle-boundary-discipline"
    "principle-build-the-lever"
    "principle-encode-lessons-in-structure"
    "principle-exhaust-the-design-space"
    "principle-experience-first"
    "principle-explain-the-number"
    "principle-fix-root-causes"
    "principle-foundational-thinking"
    "principle-guard-the-context-window"
    "principle-laziness-protocol"
    "principle-make-operations-idempotent"
    "principle-migrate-callers-then-delete-legacy-apis"
    "principle-minimize-reader-load"
    "principle-model-the-domain"
    "principle-never-block-on-the-human"
    "principle-outcome-oriented-execution"
    "principle-prove-it-works"
    "principle-redesign-from-first-principles"
    "principle-separate-before-serializing-shared-state"
    "principle-sequence-verifiable-units"
    "principle-subtract-before-you-add"
    "principle-test-behavior-not-implementation"
    "principle-type-system-discipline"
    "recall"
    "reframe"
    "sharpen"
    "swarm"
    "tdd"
    "teach"
    "technical-writing"
    "typescript-best-practices"
    "unslop"
    "why"
  )
  "addyosmani/agent-skills" = @(
    "accessibility-engineering"
    "api-and-interface-design"
    "browser-testing-with-devtools"
    "ci-cd-and-automation"
    "code-review-and-quality"
    "code-simplification"
    "constraint-driven-development"
    "context-engineering"
    "debugging-and-error-recovery"
    "deprecation-and-migration"
    "documentation-and-adrs"
    "doubt-driven-development"
    "frontend-ui-engineering"
    "git-workflow-and-versioning"
    "idea-refine"
    "incremental-implementation"
    "interview-me"
    "observability-and-instrumentation"
    "performance-optimization"
    "planning-and-task-breakdown"
    "security-and-hardening"
    "shipping-and-launch"
    "source-driven-development"
    "spec-driven-development"
    "test-driven-development"
    "using-agent-skills"
  )
  "mattpocock/skills"       = @(
    "codebase-design"
    "diagnosing-bugs"
    "domain-modeling"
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
    "cpp-pro"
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
    "security-reviewer"
    "spec-miner"
    "test-master"
    "the-fool"
  )
}

# gh skill install takes one skill per call, so the only way to cut the number of
# network round-trips is to install once and copy the result to the other agents.
# Every agent's skills directory holds the same files, so a copy is equivalent.
$canonicalAgent = "github-copilot"
$canonicalRoot = Join-Path $env:USERPROFILE ".copilot\skills"

$agentRoots = @{
  "opencode"       = Join-Path $env:USERPROFILE ".config\opencode\skills"
  "github-copilot" = $canonicalRoot
  "cursor"         = Join-Path $env:USERPROFILE ".cursor\skills"
  "codex"          = Join-Path $env:USERPROFILE ".agents\skills"
  "antigravity2.0" = Join-Path $env:USERPROFILE ".gemini\config\skills"
  "grok"           = Join-Path $env:USERPROFILE ".grok\skills"
  "kilo"           = Join-Path $env:USERPROFILE ".kilocode\skills"
  "claude-code"    = Join-Path $env:USERPROFILE ".claude\skills"
}

foreach ($repo in $skillsByRepo.Keys) {
  foreach ($skill in $skillsByRepo[$repo]) {
    Write-Host "Installing '$skill' from '$repo'..." -ForegroundColor Cyan
    gh skill install $repo $skill --agent $canonicalAgent --scope user --force
    if ($LASTEXITCODE -ne 0) {
      Write-Host "  failed, skipping copy" -ForegroundColor Red
      continue
    }

    $source = Join-Path $canonicalRoot $skill
    foreach ($agent in $agents) {
      if ($agent -eq $canonicalAgent) { continue }
      $dest = Join-Path $agentRoots[$agent] $skill
      if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
      Copy-Item $source -Destination $dest -Recurse -Force
    }
  }
}
