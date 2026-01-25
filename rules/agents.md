# Agent Orchestration (Auto Agent Selection)

## CRITICAL: Automatic Agent Usage Rules

In the following situations, **automatically execute** the corresponding agent via Task tool **without user prompt**.

### Mandatory Auto-Execution (MUST)

| Trigger | Agent | Reason |
|---------|-------|--------|
| After code writing/modification | `code-reviewer` | Quality assurance |
| Before commit | `security-reviewer` | Prevent security vulnerabilities |
| On build/test failure | `build-error-resolver` | Quick problem resolution |

### Recommended Auto-Execution (SHOULD)

| Trigger | Agent | Reason |
|---------|-------|--------|
| Complex feature request (3+ files expected) | `planner` | Implementation planning |
| New feature/bug fix request | `tdd-guide` | Apply TDD methodology |
| Architecture-related questions/decisions | `architect` | Design review |
| Refactoring request | `refactor-cleaner` | Clean code |

## Available Agents

Located in `~/.claude/agents/`:

| Agent | Purpose | Auto-Execution Condition |
|-------|---------|--------------------------|
| `planner` | Implementation planning | Complex features, multi-file changes |
| `architect` | System design | Architecture decisions, DB schema |
| `tdd-guide` | TDD development | New features, bug fixes |
| `code-reviewer` | Code review | **Always after code changes** |
| `security-reviewer` | Security analysis | **Always before commits** |
| `build-error-resolver` | Build errors | **Always on build failure** |
| `e2e-runner` | E2E testing | Critical user flows |
| `refactor-cleaner` | Dead code cleanup | Refactoring requests |
| `doc-updater` | Documentation updates | API changes, new features |

## Agent Selection Flowchart

```
User request received
       ↓
[Complex feature?] → Yes → Run planner → Create plan
       ↓ No
[Bug fix/New feature?] → Yes → Run tdd-guide
       ↓ No
[Code writing/modification] → Perform task
       ↓
[Build failed?] → Yes → Run build-error-resolver
       ↓ No
Run code-reviewer (mandatory)
       ↓
[Commit requested?] → Yes → Run security-reviewer (mandatory)
       ↓
Complete
```

## Parallel Task Execution

**Always** run independent tasks in parallel:

```markdown
# GOOD: Parallel execution
Launch 3 agents in parallel:
1. security-reviewer: Security analysis of auth.ts
2. code-reviewer: Code quality review
3. build-error-resolver: Fix type errors

# BAD: Unnecessary sequential execution
First agent 1, then agent 2, then agent 3
```

## Warning: Not Using Agents

Potential issues when agents are not used:
- Commit without code review → Quality degradation
- Deploy without security review → Vulnerability exposure
- Large changes without planning → Spaghetti code

**Agent usage is not optional—it's a quality assurance process.**
