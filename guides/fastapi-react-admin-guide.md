# FastAPI + React 어드민 개발을 위한 Claude Code 활용 가이드

이 가이드는 Python FastAPI 백엔드와 React 프론트엔드로 어드민 페이지를 개발할 때 `everything-claude-code` 리포지토리의 기법들을 활용하는 방법을 설명합니다.

---

## 1. 핵심 Rules (규칙) - 즉시 적용 권장

### 1.1 코딩 스타일 규칙

**불변성(Immutability) 원칙** - Python/React 모두 적용:

```python
# FastAPI - WRONG: 뮤테이션
def update_user(user: dict, name: str):
    user["name"] = name  # 뮤테이션!
    return user

# FastAPI - CORRECT: 불변성
def update_user(user: dict, name: str):
    return {**user, "name": name}
```

```typescript
// React - CORRECT
const updateUser = (user, name) => ({ ...user, name })
```

**파일 구조 원칙**:
- 200-400줄이 이상적, 최대 800줄
- 큰 파일보다 작은 파일 여러 개
- 기능/도메인별로 구성 (타입별 X)

### 1.2 보안 규칙

커밋 전 필수 체크리스트:
```
- [ ] 하드코딩된 시크릿 없음 (API 키, 비밀번호, 토큰)
- [ ] 모든 사용자 입력 검증됨
- [ ] SQL 인젝션 방지 (파라미터화된 쿼리)
- [ ] XSS 방지 (HTML 새니타이즈)
- [ ] Rate limiting 적용
- [ ] 에러 메시지에 민감정보 노출 안함
```

**FastAPI에서 적용**:
```python
# NEVER
api_key = "sk-proj-xxxxx"

# ALWAYS
import os
api_key = os.getenv("OPENAI_API_KEY")
if not api_key:
    raise ValueError("OPENAI_API_KEY not configured")
```

---

## 2. Backend Patterns (FastAPI에 적용)

### 2.1 Repository 패턴

```python
# repositories/user_repository.py
from abc import ABC, abstractmethod
from typing import List, Optional
from models import User, UserCreate, UserUpdate

class UserRepository(ABC):
    @abstractmethod
    async def find_all(self, filters: dict = None) -> List[User]:
        pass

    @abstractmethod
    async def find_by_id(self, id: int) -> Optional[User]:
        pass

    @abstractmethod
    async def create(self, data: UserCreate) -> User:
        pass

class SQLAlchemyUserRepository(UserRepository):
    def __init__(self, session):
        self.session = session

    async def find_all(self, filters: dict = None) -> List[User]:
        query = self.session.query(User)
        if filters and filters.get("status"):
            query = query.filter(User.status == filters["status"])
        return query.all()
```

### 2.2 Service Layer 패턴

```python
# services/user_service.py
class UserService:
    def __init__(self, user_repo: UserRepository):
        self.user_repo = user_repo

    async def get_active_users(self) -> List[User]:
        # 비즈니스 로직
        users = await self.user_repo.find_all({"status": "active"})
        return [u for u in users if u.verified]
```

### 2.3 중앙화된 에러 핸들링

```python
# exceptions.py
class ApiError(Exception):
    def __init__(self, status_code: int, message: str):
        self.status_code = status_code
        self.message = message

# main.py
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

app = FastAPI()

@app.exception_handler(ApiError)
async def api_error_handler(request: Request, exc: ApiError):
    return JSONResponse(
        status_code=exc.status_code,
        content={"success": False, "error": exc.message}
    )

@app.exception_handler(Exception)
async def general_error_handler(request: Request, exc: Exception):
    return JSONResponse(
        status_code=500,
        content={"success": False, "error": "Internal server error"}
    )
```

### 2.4 입력 검증 (Pydantic)

```python
from pydantic import BaseModel, EmailStr, validator

class UserCreate(BaseModel):
    email: EmailStr
    age: int
    name: str

    @validator("age")
    def age_must_be_valid(cls, v):
        if v < 0 or v > 150:
            raise ValueError("Age must be between 0 and 150")
        return v

    @validator("name")
    def name_must_not_be_empty(cls, v):
        if not v.strip():
            raise ValueError("Name cannot be empty")
        return v
```

### 2.5 N+1 쿼리 방지

```python
# WRONG: N+1 쿼리 문제
async def get_users_with_orders():
    users = await db.query(User).all()
    for user in users:
        user.orders = await db.query(Order).filter(Order.user_id == user.id).all()
    return users

# CORRECT: 배치 페칭
async def get_users_with_orders():
    users = await db.query(User).all()
    user_ids = [u.id for u in users]
    orders = await db.query(Order).filter(Order.user_id.in_(user_ids)).all()

    orders_by_user = {}
    for order in orders:
        orders_by_user.setdefault(order.user_id, []).append(order)

    for user in users:
        user.orders = orders_by_user.get(user.id, [])
    return users
```

---

## 3. Frontend Patterns (React 어드민에 적용)

### 3.1 Custom Hooks - 데이터 페칭

```typescript
// hooks/useQuery.ts
import { useState, useEffect, useCallback } from 'react'

interface UseQueryOptions<T> {
  onSuccess?: (data: T) => void
  onError?: (error: Error) => void
  enabled?: boolean
}

export function useQuery<T>(
  key: string,
  fetcher: () => Promise<T>,
  options?: UseQueryOptions<T>
) {
  const [data, setData] = useState<T | null>(null)
  const [error, setError] = useState<Error | null>(null)
  const [loading, setLoading] = useState(false)

  const refetch = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const result = await fetcher()
      setData(result)
      options?.onSuccess?.(result)
    } catch (err) {
      const error = err as Error
      setError(error)
      options?.onError?.(error)
    } finally {
      setLoading(false)
    }
  }, [fetcher])

  useEffect(() => {
    if (options?.enabled !== false) {
      refetch()
    }
  }, [key])

  return { data, error, loading, refetch }
}

// 사용법
const { data: users, loading, refetch } = useQuery(
  'users',
  () => fetch('/api/users').then(r => r.json())
)
```

### 3.2 Debounce Hook (검색 기능)

```typescript
// hooks/useDebounce.ts
import { useState, useEffect } from 'react'

export function useDebounce<T>(value: T, delay: number): T {
  const [debouncedValue, setDebouncedValue] = useState<T>(value)

  useEffect(() => {
    const handler = setTimeout(() => {
      setDebouncedValue(value)
    }, delay)

    return () => clearTimeout(handler)
  }, [value, delay])

  return debouncedValue
}

// 사용법 - 검색 입력
const [searchQuery, setSearchQuery] = useState('')
const debouncedQuery = useDebounce(searchQuery, 500)

useEffect(() => {
  if (debouncedQuery) {
    performSearch(debouncedQuery)
  }
}, [debouncedQuery])
```

### 3.3 어드민 테이블 가상화 (대용량 데이터)

```typescript
import { useRef } from 'react'
import { useVirtualizer } from '@tanstack/react-virtual'

export function AdminDataTable({ items }: { items: any[] }) {
  const parentRef = useRef<HTMLDivElement>(null)

  const virtualizer = useVirtualizer({
    count: items.length,
    getScrollElement: () => parentRef.current,
    estimateSize: () => 50,  // 행 높이
    overscan: 5
  })

  return (
    <div ref={parentRef} style={{ height: '600px', overflow: 'auto' }}>
      <div style={{ height: `${virtualizer.getTotalSize()}px`, position: 'relative' }}>
        {virtualizer.getVirtualItems().map(virtualRow => (
          <div
            key={virtualRow.index}
            style={{
              position: 'absolute',
              top: 0,
              transform: `translateY(${virtualRow.start}px)`,
              height: `${virtualRow.size}px`,
              width: '100%'
            }}
          >
            <TableRow data={items[virtualRow.index]} />
          </div>
        ))}
      </div>
    </div>
  )
}
```

### 3.4 폼 검증 패턴 (어드민 폼)

```typescript
interface FormData {
  name: string
  email: string
  role: string
}

interface FormErrors {
  name?: string
  email?: string
  role?: string
}

export function AdminUserForm() {
  const [formData, setFormData] = useState<FormData>({
    name: '',
    email: '',
    role: ''
  })
  const [errors, setErrors] = useState<FormErrors>({})

  const validate = (): boolean => {
    const newErrors: FormErrors = {}

    if (!formData.name.trim()) {
      newErrors.name = '이름을 입력하세요'
    }
    if (!formData.email.includes('@')) {
      newErrors.email = '유효한 이메일을 입력하세요'
    }
    if (!formData.role) {
      newErrors.role = '역할을 선택하세요'
    }

    setErrors(newErrors)
    return Object.keys(newErrors).length === 0
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!validate()) return

    try {
      await createUser(formData)
      // 성공 처리
    } catch (error) {
      // 에러 처리
    }
  }

  return (
    <form onSubmit={handleSubmit}>
      <input
        value={formData.name}
        onChange={e => setFormData(prev => ({ ...prev, name: e.target.value }))}
        placeholder="이름"
      />
      {errors.name && <span className="error">{errors.name}</span>}

      <input
        value={formData.email}
        onChange={e => setFormData(prev => ({ ...prev, email: e.target.value }))}
        placeholder="이메일"
      />
      {errors.email && <span className="error">{errors.email}</span>}

      <select
        value={formData.role}
        onChange={e => setFormData(prev => ({ ...prev, role: e.target.value }))}
      >
        <option value="">역할 선택</option>
        <option value="admin">관리자</option>
        <option value="user">사용자</option>
      </select>
      {errors.role && <span className="error">{errors.role}</span>}

      <button type="submit">저장</button>
    </form>
  )
}
```

### 3.5 성능 최적화 (메모이제이션)

```typescript
import { useMemo, useCallback, memo } from 'react'

// useMemo - 비싼 계산
const sortedUsers = useMemo(() => {
  return users.sort((a, b) => b.createdAt - a.createdAt)
}, [users])

// useCallback - 자식 컴포넌트에 전달하는 함수
const handleSearch = useCallback((query: string) => {
  setSearchQuery(query)
}, [])

// React.memo - 순수 컴포넌트
export const UserCard = memo<UserCardProps>(({ user }) => {
  return (
    <div className="user-card">
      <h3>{user.name}</h3>
      <p>{user.email}</p>
    </div>
  )
})
```

---

## 4. Agents (서브에이전트) 활용법

### 4.1 설정 방법

```bash
# 에이전트 복사
cp everything-claude-code/agents/*.md ~/.claude/agents/
```

### 4.2 주요 에이전트와 사용 시점

| 에이전트 | 용도 | 언제 사용? |
|---------|------|-----------|
| **planner** | 구현 계획 수립 | 복잡한 기능 개발 전 |
| **code-reviewer** | 코드 리뷰 | 코드 작성 후 즉시 |
| **tdd-guide** | TDD 개발 | 새 기능, 버그 수정 |
| **security-reviewer** | 보안 분석 | 커밋 전 |
| **build-error-resolver** | 빌드 오류 해결 | 빌드 실패 시 |

### 4.3 Planner 에이전트 활용 예시

복잡한 기능 개발 전 계획을 세울 때:

```
User: 사용자 권한 관리 기능을 구현해야 해

Claude: planner 에이전트를 사용하여 계획을 세웁니다...

# Implementation Plan: 사용자 권한 관리

## Overview
RBAC(Role-Based Access Control) 시스템 구현

## Implementation Steps

### Phase 1: 백엔드 (FastAPI)
1. **모델 정의** (models/permission.py)
   - Role, Permission, UserRole 모델
2. **Repository 구현** (repositories/permission_repository.py)
3. **Service 구현** (services/permission_service.py)
4. **API 엔드포인트** (routers/permissions.py)

### Phase 2: 프론트엔드 (React)
1. **권한 Context** (contexts/PermissionContext.tsx)
2. **권한 관리 페이지** (pages/admin/Permissions.tsx)
3. **권한 체크 HOC** (components/withPermission.tsx)

## Testing Strategy
- Unit tests: 권한 체크 로직
- Integration tests: API 엔드포인트
- E2E tests: 권한에 따른 UI 변경
```

---

## 5. Commands (슬래시 커맨드) 활용

### 5.1 설정 방법

```bash
cp everything-claude-code/commands/*.md ~/.claude/commands/
```

### 5.2 주요 커맨드

| 커맨드 | 설명 | 사용 예 |
|--------|------|---------|
| `/tdd` | TDD 워크플로우 | `/tdd 사용자 검증 함수 만들어줘` |
| `/plan` | 구현 계획 수립 | `/plan 대시보드 기능 구현` |
| `/code-review` | 코드 리뷰 | `/code-review` (변경된 파일 리뷰) |
| `/build-fix` | 빌드 오류 수정 | `/build-fix` (빌드 실패 시) |

### 5.3 TDD 워크플로우 예시

```
User: /tdd FastAPI에서 사용자 이메일 검증 함수 만들어줘

Claude (tdd-guide):

## Step 1: 인터페이스 정의

```python
# validators/email.py
def validate_email(email: str) -> bool:
    """이메일 유효성 검사"""
    raise NotImplementedError
```

## Step 2: 테스트 작성 (RED)

```python
# tests/test_email.py
import pytest
from validators.email import validate_email

def test_valid_email():
    assert validate_email("user@example.com") == True

def test_invalid_email_no_at():
    assert validate_email("userexample.com") == False

def test_invalid_email_empty():
    assert validate_email("") == False
```

## Step 3: 테스트 실행 (실패 확인)

```bash
pytest tests/test_email.py
# FAIL - NotImplementedError
```

## Step 4: 구현 (GREEN)

```python
import re

def validate_email(email: str) -> bool:
    if not email:
        return False
    pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    return bool(re.match(pattern, email))
```

## Step 5: 테스트 통과 확인

```bash
pytest tests/test_email.py
# PASS - 3 tests passed
```
```

---

## 6. Hooks (자동화 훅) 활용

### 6.1 유용한 훅 설정

`~/.claude/settings.json`에 추가:

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "tool == \"Edit\" && tool_input.file_path matches \"\\\\.(ts|tsx|js|jsx)$\"",
        "hooks": [{
          "type": "command",
          "command": "#!/bin/bash\nfile_path=$(cat | jq -r '.tool_input.file_path')\nconsole_logs=$(grep -n 'console\\\\.log' \"$file_path\" 2>/dev/null || true)\nif [ -n \"$console_logs\" ]; then\n  echo \"[Hook] WARNING: console.log found\" >&2\n  echo \"$console_logs\" | head -5 >&2\nfi"
        }],
        "description": "JS/TS 파일 편집 후 console.log 경고"
      },
      {
        "matcher": "tool == \"Edit\" && tool_input.file_path matches \"\\\\.py$\"",
        "hooks": [{
          "type": "command",
          "command": "#!/bin/bash\nfile_path=$(cat | jq -r '.tool_input.file_path')\nruff check \"$file_path\" 2>&1 | head -10 >&2 || true"
        }],
        "description": "Python 파일 편집 후 Ruff 린팅"
      },
      {
        "matcher": "tool == \"Edit\" && tool_input.file_path matches \"\\\\.(ts|tsx)$\"",
        "hooks": [{
          "type": "command",
          "command": "#!/bin/bash\nfile_path=$(cat | jq -r '.tool_input.file_path')\ndir=$(dirname \"$file_path\")\nwhile [ \"$dir\" != \"/\" ] && [ ! -f \"$dir/tsconfig.json\" ]; do dir=$(dirname \"$dir\"); done\nif [ -f \"$dir/tsconfig.json\" ]; then\n  cd \"$dir\" && npx tsc --noEmit 2>&1 | grep \"$file_path\" | head -5 >&2 || true\nfi"
        }],
        "description": "TypeScript 파일 편집 후 타입 체크"
      }
    ]
  }
}
```

### 6.2 훅 설명

| 훅 | 트리거 | 동작 |
|----|--------|------|
| console.log 경고 | JS/TS 파일 편집 후 | console.log 발견 시 경고 |
| Ruff 린팅 | Python 파일 편집 후 | Ruff로 린팅 |
| TypeScript 체크 | TS 파일 편집 후 | tsc --noEmit 실행 |

---

## 7. 프로젝트 CLAUDE.md 템플릿

실제 FastAPI + React 프로젝트에 적용할 CLAUDE.md:

```markdown
# CLAUDE.md

This file provides guidance to Claude Code when working with this project.

## Tech Stack
- Backend: Python 3.11, FastAPI, SQLAlchemy, PostgreSQL
- Frontend: React 18, TypeScript, TailwindCSS
- Testing: pytest (backend), Vitest (frontend)

## Project Structure

backend/
├── app/
│   ├── routers/      # API 엔드포인트
│   ├── services/     # 비즈니스 로직
│   ├── repositories/ # 데이터 접근
│   ├── models/       # SQLAlchemy 모델
│   └── schemas/      # Pydantic 스키마
frontend/
├── src/
│   ├── pages/        # 페이지 컴포넌트
│   ├── components/   # 재사용 컴포넌트
│   ├── hooks/        # 커스텀 훅
│   └── services/     # API 클라이언트

## Commands

### Backend
cd backend && uvicorn app.main:app --reload
pytest                    # 전체 테스트
pytest tests/test_api.py  # 특정 파일 테스트
ruff check .              # 린팅
ruff format .             # 포매팅

### Frontend
cd frontend && npm run dev
npm run test              # Vitest 실행
npm run build             # 프로덕션 빌드
npm run lint              # ESLint

## Coding Standards
- Python: Ruff 린터, Ruff 포매터 (Black 호환)
- TypeScript: ESLint, Prettier
- 불변성 패턴 사용 (mutation 금지)
- 파일 최대 800줄, 함수 최대 50줄

## API Response Format

```python
class ApiResponse(BaseModel):
    success: bool
    data: Optional[Any] = None
    error: Optional[str] = None
```

## Git Workflow
- Conventional commits: feat:, fix:, refactor:, docs:, test:
- PR 전 pytest + npm run test 통과 필수
- 80% 이상 테스트 커버리지 유지

## Security Checklist
- 하드코딩된 시크릿 금지
- 모든 API 입력 Pydantic으로 검증
- SQL은 ORM 또는 파라미터화 쿼리만 사용
```

---

## 8. 적용 순서 추천

### 1단계: 즉시 적용 (5분)
- 보안 체크리스트 숙지
- 불변성, 파일 구조 원칙 적용

### 2단계: 프로젝트 설정 (30분)
- 프로젝트 루트에 CLAUDE.md 작성
- `~/.claude/` 디렉토리에 agents, commands 복사

```bash
mkdir -p ~/.claude/agents ~/.claude/commands ~/.claude/rules
cp everything-claude-code/agents/*.md ~/.claude/agents/
cp everything-claude-code/commands/*.md ~/.claude/commands/
cp everything-claude-code/rules/*.md ~/.claude/rules/
```

### 3단계: 개발 워크플로우 (일상 적용)
- `/plan` → 기능 개발 전 계획
- `/tdd` → TDD로 구현
- `/code-review` → 코드 리뷰

### 4단계: 자동화 (선택)
- hooks 설정 (린팅, 타입체크 자동화)

---

## 참고 자료

- [rules/security.md](../rules/security.md) - 보안 가이드라인
- [rules/coding-style.md](../rules/coding-style.md) - 코딩 스타일
- [skills/backend-patterns.md](../skills/backend-patterns.md) - 백엔드 패턴
- [skills/frontend-patterns.md](../skills/frontend-patterns.md) - 프론트엔드 패턴
- [agents/](../agents/) - 서브에이전트 목록
- [commands/](../commands/) - 슬래시 커맨드 목록
