# 설치 가이드

이 문서는 `everything-claude-code`의 agents, commands, rules를 전역 Claude Code 설정(`~/.claude/`)에 설치하는 방법을 설명합니다.

## 빠른 시작

```bash
# 저장소 클론
git clone git@github.com:kyoungmook/everything-claude-code.git
cd everything-claude-code

# 대화형 TUI로 설치
./install.sh

# 또는 전체 설치 (심볼릭 링크, 권장)
./install.sh --all --link
```

## 설치 방법

### 1. 대화형 TUI 모드 (권장)

```bash
./install.sh
```

TUI에서 선택할 수 있는 옵션:
- **카테고리 선택**: agents, commands, rules 중 원하는 것만
- **개별 파일 선택**: 각 카테고리 내 특정 파일만
- **설치 방식**: 복사(Copy) 또는 심볼릭 링크(Link)
- **충돌 처리**: 건너뛰기, 백업, 덮어쓰기

#### gum 설치 시 더 나은 UI

```bash
brew install gum  # macOS
# 또는
go install github.com/charmbracelet/gum@latest
```

gum이 설치되면 예쁜 TUI로 실행됩니다:

```
╔════════════════════════════════════════════╗
║  Claude Code 설정 설치 도구               ║
║  agents, commands, rules 관리            ║
╚════════════════════════════════════════════╝

무엇을 하시겠습니까?
> 📦 설치 (Install)
  🗑️  제거 (Uninstall)
  📊 상태 확인 (Status)
  ❌ 종료 (Exit)
```

### 2. 비대화형 모드

CI/CD나 스크립트에서 사용:

```bash
# 전체 설치 (복사)
./install.sh --all

# 전체 설치 (심볼릭 링크) - 권장
./install.sh --all --link

# 기존 파일 백업 후 설치
./install.sh --all --link --backup

# 강제 덮어쓰기
./install.sh --all --link --force
```

## 명령어 옵션

| 옵션 | 설명 |
|------|------|
| (없음) | 대화형 TUI 모드 |
| `-a, --all` | 모든 설정 설치 |
| `-l, --link` | 심볼릭 링크로 설치 |
| `-c, --copy` | 파일 복사로 설치 (기본값) |
| `-f, --force` | 기존 파일 덮어쓰기 |
| `-b, --backup` | 기존 파일 백업 후 설치 |
| `-u, --uninstall` | 설치된 파일 제거 |
| `-s, --status` | 현재 설치 상태 확인 |
| `-h, --help` | 도움말 출력 |

## 설치되는 항목

### agents/ → ~/.claude/agents/

서브에이전트 (Task tool로 호출):

| 파일 | 용도 |
|------|------|
| `planner.md` | 복잡한 기능 구현 계획 수립 |
| `architect.md` | 시스템 설계 및 아키텍처 결정 |
| `tdd-guide.md` | TDD 방식 개발 가이드 |
| `code-reviewer.md` | 코드 품질 및 보안 리뷰 |
| `security-reviewer.md` | 보안 취약점 분석 |
| `build-error-resolver.md` | 빌드/타입 오류 해결 |
| `e2e-runner.md` | E2E 테스트 실행 |
| `refactor-cleaner.md` | 데드코드 정리 및 리팩토링 |
| `doc-updater.md` | 문서 업데이트 |

### commands/ → ~/.claude/commands/

슬래시 커맨드 (`/명령어`로 호출):

| 파일 | 커맨드 | 용도 |
|------|--------|------|
| `tdd.md` | `/tdd` | TDD 워크플로우 |
| `plan.md` | `/plan` | 구현 계획 수립 |
| `code-review.md` | `/code-review` | 코드 리뷰 |
| `build-fix.md` | `/build-fix` | 빌드 오류 수정 |
| `e2e.md` | `/e2e` | E2E 테스트 |
| `refactor-clean.md` | `/refactor-clean` | 리팩토링 |
| `test-coverage.md` | `/test-coverage` | 테스트 커버리지 |
| `update-docs.md` | `/update-docs` | 문서 업데이트 |
| `learn.md` | `/learn` | 코드베이스 학습 |
| `update-codemaps.md` | `/update-codemaps` | 코드맵 업데이트 |

### rules/ → ~/.claude/rules/

전역 규칙 (항상 자동 적용):

| 파일 | 용도 |
|------|------|
| `agents.md` | 에이전트 자동 선택 규칙 |
| `coding-style.md` | 코딩 스타일 가이드 |
| `security.md` | 보안 체크리스트 |
| `testing.md` | 테스트 가이드라인 |
| `git-workflow.md` | Git 워크플로우 |
| `patterns.md` | 디자인 패턴 |
| `performance.md` | 성능 최적화 |
| `hooks.md` | 훅 사용 가이드 |

## 복사 vs 심볼릭 링크

### 복사 (Copy)

```bash
./install.sh --all --copy
```

- 파일을 `~/.claude/`에 복사
- 원본과 독립적
- 업데이트하려면 다시 설치 필요

### 심볼릭 링크 (Link) - 권장

```bash
./install.sh --all --link
```

- 원본 파일을 가리키는 링크 생성
- `git pull`하면 자동으로 업데이트됨
- 저장소를 삭제하면 링크가 깨짐

## 상태 확인

```bash
./install.sh --status
```

출력 예시:

```
=== Claude Code 설정 상태 ===

[agents]
  ✓ planner.md (링크)
  ✓ code-reviewer.md (링크)
  ~ security-reviewer.md (다름)
  ✗ architect.md (미설치)

[commands]
  ✓ tdd.md (동일)
  ...
```

| 상태 | 의미 |
|------|------|
| `✓ (링크)` | 심볼릭 링크로 설치됨 |
| `✓ (동일)` | 복사본이 원본과 동일 |
| `~ (다름)` | 복사본이 원본과 다름 |
| `~ (다른 링크)` | 다른 파일을 가리킴 |
| `✗ (미설치)` | 설치되지 않음 |

## 제거

```bash
# 대화형
./install.sh
# → 🗑️ 제거 (Uninstall) 선택

# 비대화형 (전체 제거)
./install.sh --uninstall
```

## 업데이트

### 심볼릭 링크로 설치한 경우

```bash
cd everything-claude-code
git pull
# 자동으로 적용됨
```

### 복사로 설치한 경우

```bash
cd everything-claude-code
git pull
./install.sh --all --force
# 또는 TUI에서 덮어쓰기 선택
```

## 적용 확인

설치 후 **Claude Code 세션을 재시작**해야 적용됩니다.

```bash
# VSCode에서
# Cmd+Shift+P → "Claude Code: Restart"

# 터미널에서
# 현재 세션 종료 후 다시 실행
```

확인 방법:

```
# 에이전트 테스트
"planner 에이전트로 이 기능 계획 세워줘"

# 커맨드 테스트
/tdd 사용자 로그인 함수 만들어줘
```

## 문제 해결

### 권한 오류

```bash
chmod +x install.sh
```

### 링크가 깨진 경우

```bash
./install.sh --status  # 상태 확인
./install.sh --all --link --force  # 재설치
```

### gum이 작동하지 않는 경우

gum 없이도 bash 기반 TUI로 동작합니다. 또는 비대화형 모드 사용:

```bash
./install.sh --all --link
```

## 프로젝트별 설정

전역 설정 외에 프로젝트별로 커스텀하려면 프로젝트 루트에 `CLAUDE.md` 작성:

```markdown
# CLAUDE.md

## Agent Rules (이 프로젝트 전용)

- API 코드 수정 시 → security-reviewer 필수 실행
- React 컴포넌트 작성 후 → code-reviewer 실행
```

자세한 내용은 [examples/](examples/) 폴더 참조.
