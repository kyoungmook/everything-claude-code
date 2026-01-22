#!/bin/bash

# Claude Code 설정 설치 스크립트 (TUI 버전)
# agents, commands, rules를 ~/.claude/에 선택적으로 설치합니다

# set -e 제거 - 오류 발생해도 계속 진행
# set -e

# 디버그 모드 (-d 또는 --debug 옵션으로 활성화)
DEBUG=0

debug_log() {
    [[ "$DEBUG" == "1" ]] && echo -e "\033[0;35m[DEBUG] $1\033[0m" >&2
    return 0
}

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# 스크립트 위치 기준 프로젝트 루트
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"

debug_log "SCRIPT_DIR: $SCRIPT_DIR"
debug_log "CLAUDE_DIR: $CLAUDE_DIR"

# gum 사용 가능 여부
HAS_GUM=false
if command -v gum &> /dev/null; then
    HAS_GUM=true
fi
debug_log "HAS_GUM: $HAS_GUM"

# 사용법 출력
usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Claude Code 설정을 전역 ~/.claude/에 설치합니다."
    echo ""
    echo "Options:"
    echo "  (인수 없음)    대화형 TUI 모드로 실행"
    echo "  -a, --all      모든 설정 설치 (비대화형)"
    echo "  -l, --link     심볼릭 링크로 설치"
    echo "  -c, --copy     파일 복사로 설치 (기본값)"
    echo "  -f, --force    기존 파일 덮어쓰기"
    echo "  -b, --backup   기존 파일 백업 후 설치"
    echo "  -u, --uninstall 설치된 파일 제거"
    echo "  -s, --status   현재 설치 상태 확인"
    echo "  -h, --help     도움말 출력"
    echo ""
    echo "Examples:"
    echo "  $0              # TUI 모드"
    echo "  $0 --all --link # 전체 심볼릭 링크 설치"
}

# 헤더 출력
print_header() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}  ${BOLD}Claude Code 설정 설치 도구${NC}               ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}  agents, commands, rules 관리            ${CYAN}║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════╝${NC}"
    echo ""
}

# 도움말 표시
show_help() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}  ${BOLD}Claude Code 설정 설치 도구 - 도움말${NC}                       ${CYAN}║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${BOLD}📦 설치${NC}"
    echo "   agents, commands, rules를 ~/.claude/에 설치합니다."
    echo "   - agents:   서브에이전트 (Task tool로 자동 호출)"
    echo "   - commands: 슬래시 커맨드 (/tdd, /plan 등)"
    echo "   - rules:    전역 규칙 (항상 자동 적용)"
    echo ""
    echo -e "${BOLD}🔗 설치 방식${NC}"
    echo "   - 링크 (권장): 심볼릭 링크로 설치. git pull시 자동 업데이트"
    echo "   - 복사: 파일을 복사. 원본과 독립적"
    echo ""
    echo -e "${BOLD}📊 상태 확인${NC}"
    echo "   현재 설치된 파일들의 상태를 확인합니다."
    echo "   - ✓ (링크): 심볼릭 링크로 설치됨"
    echo "   - ✓ (동일): 복사본이 원본과 동일"
    echo "   - ~ (수정됨): 복사본이 원본과 다름"
    echo "   - ✗ (미설치): 설치되지 않음"
    echo ""
    echo -e "${BOLD}🗑️  제거${NC}"
    echo "   설치된 파일들을 ~/.claude/에서 제거합니다."
    echo ""
    echo -e "${BOLD}💡 팁${NC}"
    echo "   - 설치 후 Claude Code 세션을 재시작하세요"
    echo "   - 링크로 설치하면 이 저장소를 git pull할 때 자동 업데이트됩니다"
    echo "   - 자세한 내용: INSTALL.md 참조"
    echo ""
}

# gum 메인 메뉴
gum_main_menu() {
    debug_log "gum_main_menu 시작"

    local choice
    choice=$(gum choose --header "무엇을 하시겠습니까?" \
        "📦 설치" \
        "🗑️  제거" \
        "📊 상태 확인" \
        "❓ 도움말" \
        "❌ 종료") || true

    debug_log "선택됨: $choice"

    case "$choice" in
        "📦 설치")
            debug_log "설치 플로우 시작"
            gum_install_flow
            ;;
        "🗑️  제거")
            debug_log "제거 플로우 시작"
            gum_uninstall_flow
            ;;
        "📊 상태 확인")
            debug_log "상태 확인"
            check_status
            echo ""
            echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
            read -n 1 -s || true
            gum_main_menu
            ;;
        "❓ 도움말")
            debug_log "도움말"
            show_help
            echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
            read -n 1 -s || true
            gum_main_menu
            ;;
        "❌ 종료")
            echo -e "${GREEN}안녕히 가세요!${NC}"
            exit 0
            ;;
        *)
            debug_log "알 수 없는 선택, 메뉴로 복귀"
            gum_main_menu
            ;;
    esac
}

# gum 설치 플로우
gum_install_flow() {
    debug_log "gum_install_flow 진입"

    echo ""
    gum style --foreground 212 --bold "설치할 카테고리를 선택하세요 (Space로 선택, Enter로 확인)"
    echo ""

    local categories
    categories=$(gum choose --no-limit --header "카테고리 선택:" \
        "agents (서브에이전트)" \
        "commands (슬래시 커맨드)" \
        "rules (전역 규칙)") || true

    debug_log "선택된 카테고리: $categories"

    if [[ -z "$categories" ]]; then
        gum style --foreground 196 "선택된 항목이 없습니다."
        echo ""
        echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
        read -n 1 -s || true
        gum_main_menu
        return
    fi

    # 선택된 카테고리에서 파일 선택
    local selected_files=()

    while IFS= read -r cat; do
        [[ -z "$cat" ]] && continue

        local dir_name
        dir_name=$(echo "$cat" | cut -d' ' -f1)
        local source_dir="$SCRIPT_DIR/$dir_name"

        debug_log "처리 중인 카테고리: $dir_name, 경로: $source_dir"

        if [[ -d "$source_dir" ]]; then
            echo ""
            gum style --foreground 214 --bold "[$dir_name] 설치할 파일을 선택하세요:"

            local files=()
            files+=("[전체 선택]")
            files+=("[전체 해제]")
            for f in "$source_dir"/*.md; do
                [[ -f "$f" ]] && files+=("$(basename "$f")")
            done

            debug_log "파일 목록: ${files[*]}"

            if [[ ${#files[@]} -gt 2 ]]; then
                local chosen
                chosen=$(printf '%s\n' "${files[@]}" | gum choose --no-limit --header "$dir_name 파일:") || true

                debug_log "선택된 파일: $chosen"

                # 전체 선택 / 전체 해제 처리
                if echo "$chosen" | grep -q "\[전체 선택\]"; then
                    debug_log "전체 선택 처리"
                    for f in "$source_dir"/*.md; do
                        [[ -f "$f" ]] && selected_files+=("$dir_name/$(basename "$f")")
                    done
                elif echo "$chosen" | grep -q "\[전체 해제\]"; then
                    debug_log "전체 해제 - 이 카테고리 건너뜀"
                else
                    while IFS= read -r file; do
                        if [[ -n "$file" && "$file" != "[전체 선택]" && "$file" != "[전체 해제]" ]]; then
                            selected_files+=("$dir_name/$file")
                        fi
                    done <<< "$chosen"
                fi
            fi
        fi
    done <<< "$categories"

    debug_log "최종 선택된 파일 수: ${#selected_files[@]}"
    debug_log "파일 목록: ${selected_files[*]}"

    if [[ ${#selected_files[@]} -eq 0 ]]; then
        gum style --foreground 196 "선택된 파일이 없습니다."
        echo ""
        echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
        read -n 1 -s || true
        gum_main_menu
        return
    fi

    # 설치 모드 선택
    echo ""
    local mode
    mode=$(gum choose --header "설치 방식:" \
        "🔗 링크 (심볼릭 링크) - 권장, git pull시 자동 업데이트" \
        "📁 복사 - 독립적인 파일 복사") || true

    debug_log "설치 모드: $mode"

    local install_mode="copy"
    [[ "$mode" == *"링크"* ]] && install_mode="link"

    # 기존 파일 처리 방식
    echo ""
    local conflict
    conflict=$(gum choose --header "기존 파일이 있으면:" \
        "⏭️  건너뛰기" \
        "💾 백업 후 설치" \
        "⚠️  덮어쓰기") || true

    debug_log "충돌 처리: $conflict"

    local force_mode=""
    case "$conflict" in
        *"백업"*) force_mode="backup" ;;
        *"덮어쓰기"*) force_mode="force" ;;
    esac

    # 확인
    echo ""
    gum style --foreground 212 --bold "설치 요약:"
    echo "  방식: $install_mode"
    echo "  충돌 처리: ${force_mode:-건너뛰기}"
    echo "  파일 수: ${#selected_files[@]}"
    echo ""

    if gum confirm "설치를 진행하시겠습니까?"; then
        debug_log "설치 시작"
        install_selected_files "$install_mode" "$force_mode" "${selected_files[@]}"
    else
        gum style --foreground 196 "취소되었습니다."
    fi

    debug_log "설치 플로우 완료, 메뉴로 복귀 대기"
    echo ""
    echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
    read -n 1 -s || true
    debug_log "키 입력 받음, 메뉴로 복귀"
    gum_main_menu
}

# gum 제거 플로우
gum_uninstall_flow() {
    debug_log "gum_uninstall_flow 진입"

    echo ""
    gum style --foreground 212 --bold "제거할 카테고리를 선택하세요:"
    echo ""

    local categories
    categories=$(gum choose --no-limit --header "카테고리 선택:" \
        "agents" \
        "commands" \
        "rules") || true

    debug_log "제거 카테고리: $categories"

    if [[ -z "$categories" ]]; then
        gum style --foreground 196 "선택된 항목이 없습니다."
        echo ""
        echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
        read -n 1 -s || true
        gum_main_menu
        return
    fi

    if gum confirm "선택한 카테고리의 파일을 제거하시겠습니까?"; then
        local dirs=()
        while IFS= read -r cat; do
            [[ -n "$cat" ]] && dirs+=("$cat")
        done <<< "$categories"
        uninstall_files "${dirs[@]}"
    fi

    echo ""
    echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
    read -n 1 -s || true
    gum_main_menu
}

# Bash 메인 메뉴 (gum 없을 때)
bash_main_menu() {
    debug_log "bash_main_menu 시작"

    echo ""
    echo -e "${BOLD}무엇을 하시겠습니까?${NC}"
    echo ""
    echo "  1) 설치"
    echo "  2) 제거"
    echo "  3) 상태 확인"
    echo "  4) 도움말"
    echo "  5) 종료"
    echo ""
    read -rp "선택 [1-5]: " choice || true

    debug_log "선택: $choice"

    case "$choice" in
        1) bash_install_flow ;;
        2) bash_uninstall_flow ;;
        3)
            check_status
            echo ""
            echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
            read -n 1 -s || true
            bash_main_menu
            ;;
        4)
            show_help
            echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
            read -n 1 -s || true
            bash_main_menu
            ;;
        5) echo -e "${GREEN}안녕히 가세요!${NC}"; exit 0 ;;
        *) echo -e "${RED}잘못된 선택입니다.${NC}"; bash_main_menu ;;
    esac
}

# Bash 설치 플로우
bash_install_flow() {
    debug_log "bash_install_flow 진입"

    echo ""
    echo -e "${BOLD}설치할 카테고리를 선택하세요 (쉼표로 구분):${NC}"
    echo "  1) agents"
    echo "  2) commands"
    echo "  3) rules"
    echo "  4) 전체"
    echo ""
    read -rp "선택 [1-4, 예: 1,2]: " cat_choice || true

    local dirs=()
    case "$cat_choice" in
        *4*) dirs=("agents" "commands" "rules") ;;
        *)
            [[ "$cat_choice" == *1* ]] && dirs+=("agents")
            [[ "$cat_choice" == *2* ]] && dirs+=("commands")
            [[ "$cat_choice" == *3* ]] && dirs+=("rules")
            ;;
    esac

    if [[ ${#dirs[@]} -eq 0 ]]; then
        echo -e "${RED}선택된 항목이 없습니다.${NC}"
        echo ""
        echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
        read -n 1 -s || true
        bash_main_menu
        return
    fi

    # 각 카테고리별 파일 선택
    local selected_files=()
    for dir in "${dirs[@]}"; do
        echo ""
        echo -e "${BOLD}[$dir] 파일을 선택하세요:${NC}"
        echo "  0) 전체 선택"

        local files=()
        local i=1
        for f in "$SCRIPT_DIR/$dir"/*.md; do
            [[ -f "$f" ]] || continue
            local fname=$(basename "$f")
            files+=("$fname")
            echo "  $i) $fname"
            ((i++))
        done

        echo ""
        read -rp "선택 [0: 전체, 또는 쉼표로 구분된 번호]: " file_choice || true

        if [[ "$file_choice" == "0" || "$file_choice" == *"0"* ]]; then
            for fname in "${files[@]}"; do
                selected_files+=("$dir/$fname")
            done
        else
            IFS=',' read -ra selections <<< "$file_choice"
            for sel in "${selections[@]}"; do
                sel=$(echo "$sel" | tr -d ' ')
                if [[ "$sel" =~ ^[0-9]+$ ]] && [[ $sel -ge 1 ]] && [[ $sel -le ${#files[@]} ]]; then
                    selected_files+=("$dir/${files[$((sel-1))]}")
                fi
            done
        fi
    done

    if [[ ${#selected_files[@]} -eq 0 ]]; then
        echo -e "${RED}선택된 파일이 없습니다.${NC}"
        echo ""
        echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
        read -n 1 -s || true
        bash_main_menu
        return
    fi

    # 설치 모드 선택
    echo ""
    echo -e "${BOLD}설치 방식:${NC}"
    echo "  1) 복사"
    echo "  2) 심볼릭 링크 (권장)"
    read -rp "선택 [1-2]: " mode_choice || true

    local install_mode="copy"
    [[ "$mode_choice" == "2" ]] && install_mode="link"

    # 충돌 처리
    echo ""
    echo -e "${BOLD}기존 파일이 있으면:${NC}"
    echo "  1) 건너뛰기"
    echo "  2) 백업 후 설치"
    echo "  3) 덮어쓰기"
    read -rp "선택 [1-3]: " conflict_choice || true

    local force_mode=""
    case "$conflict_choice" in
        2) force_mode="backup" ;;
        3) force_mode="force" ;;
    esac

    echo ""
    echo -e "${BOLD}설치 요약:${NC}"
    echo "  방식: $install_mode"
    echo "  파일 수: ${#selected_files[@]}"
    echo ""
    read -rp "계속하시겠습니까? [y/N]: " confirm || true

    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        install_selected_files "$install_mode" "$force_mode" "${selected_files[@]}"
    else
        echo -e "${YELLOW}취소되었습니다.${NC}"
    fi

    echo ""
    echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
    read -n 1 -s || true
    bash_main_menu
}

# Bash 제거 플로우
bash_uninstall_flow() {
    debug_log "bash_uninstall_flow 진입"

    echo ""
    echo -e "${BOLD}제거할 카테고리를 선택하세요:${NC}"
    echo "  1) agents"
    echo "  2) commands"
    echo "  3) rules"
    echo "  4) 전체"
    read -rp "선택 [1-4]: " choice || true

    local dirs=()
    case "$choice" in
        1) dirs=("agents") ;;
        2) dirs=("commands") ;;
        3) dirs=("rules") ;;
        4) dirs=("agents" "commands" "rules") ;;
        *)
            echo -e "${RED}잘못된 선택입니다.${NC}"
            echo ""
            echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
            read -n 1 -s || true
            bash_main_menu
            return
            ;;
    esac

    read -rp "정말 제거하시겠습니까? [y/N]: " confirm || true
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        uninstall_files "${dirs[@]}"
    fi

    echo ""
    echo -e "${CYAN}아무 키나 누르면 계속...${NC}"
    read -n 1 -s || true
    bash_main_menu
}

# 선택된 파일 설치
install_selected_files() {
    local mode=$1
    local force=$2
    shift 2
    local files=("$@")

    debug_log "install_selected_files: mode=$mode, force=$force, files=${#files[@]}"

    echo ""
    echo -e "${BLUE}=== 설치 시작 ===${NC}"

    local installed=0
    local skipped=0
    local backed_up=0

    for file_path in "${files[@]}"; do
        local dir_name=$(dirname "$file_path")
        local filename=$(basename "$file_path")
        local source_file="$SCRIPT_DIR/$file_path"
        local target_dir="$CLAUDE_DIR/$dir_name"
        local target_file="$target_dir/$filename"

        debug_log "처리 중: $source_file -> $target_file"

        mkdir -p "$target_dir"

        # 기존 파일 처리
        if [[ -e "$target_file" || -L "$target_file" ]]; then
            if [[ "$force" == "force" ]]; then
                rm -f "$target_file"
            elif [[ "$force" == "backup" ]]; then
                local backup_file="${target_file}.backup.$(date +%Y%m%d%H%M%S)"
                mv "$target_file" "$backup_file"
                echo -e "  ${YELLOW}백업${NC}: $filename"
                ((backed_up++)) || true
            else
                echo -e "  ${YELLOW}건너뜀${NC}: $filename (이미 존재)"
                ((skipped++)) || true
                continue
            fi
        fi

        # 설치
        if [[ "$mode" == "link" ]]; then
            ln -s "$source_file" "$target_file"
            echo -e "  ${GREEN}링크${NC}: $dir_name/$filename"
        else
            cp "$source_file" "$target_file"
            echo -e "  ${GREEN}복사${NC}: $dir_name/$filename"
        fi
        ((installed++)) || true
    done

    echo ""
    echo -e "${GREEN}=== 설치 완료 ===${NC}"
    echo -e "  설치됨: ${GREEN}$installed${NC}개"
    echo -e "  건너뜀: ${YELLOW}$skipped${NC}개"
    [[ $backed_up -gt 0 ]] && echo -e "  백업됨: ${YELLOW}$backed_up${NC}개"

    debug_log "install_selected_files 완료"
}

# 파일 제거
uninstall_files() {
    local dirs=("$@")

    debug_log "uninstall_files: dirs=${dirs[*]}"

    echo ""
    echo -e "${BLUE}=== 제거 시작 ===${NC}"

    local removed=0

    for dir in "${dirs[@]}"; do
        local source_dir="$SCRIPT_DIR/$dir"
        local target_dir="$CLAUDE_DIR/$dir"

        [[ -d "$target_dir" ]] || continue

        echo -e "${BLUE}[$dir]${NC}"

        for file in "$source_dir"/*.md; do
            [[ -f "$file" ]] || continue
            local filename=$(basename "$file")
            local target_file="$target_dir/$filename"

            if [[ -e "$target_file" || -L "$target_file" ]]; then
                rm -f "$target_file"
                echo -e "  ${RED}제거${NC}: $filename"
                ((removed++)) || true
            fi
        done
    done

    echo ""
    echo -e "${GREEN}=== 제거 완료 ===${NC}"
    echo -e "  제거됨: ${RED}$removed${NC}개"
}

# 상태 확인
check_status() {
    debug_log "check_status 시작"

    echo ""
    echo -e "${BLUE}=== 설치 상태 ===${NC}"
    echo ""

    local dirs=("agents" "commands" "rules")

    for dir in "${dirs[@]}"; do
        local target_dir="$CLAUDE_DIR/$dir"
        local source_dir="$SCRIPT_DIR/$dir"

        echo -e "${YELLOW}[$dir]${NC}"

        if [[ ! -d "$target_dir" ]]; then
            echo "  디렉토리 없음: $target_dir"
            echo ""
            continue
        fi

        if [[ -d "$source_dir" ]]; then
            for file in "$source_dir"/*.md; do
                [[ -f "$file" ]] || continue
                local filename=$(basename "$file")
                local target_file="$target_dir/$filename"

                if [[ -L "$target_file" ]]; then
                    local link_target=$(readlink "$target_file")
                    if [[ "$link_target" == "$file" ]]; then
                        echo -e "  ${GREEN}✓${NC} $filename (링크)"
                    else
                        echo -e "  ${YELLOW}~${NC} $filename (다른 링크)"
                    fi
                elif [[ -f "$target_file" ]]; then
                    if diff -q "$file" "$target_file" > /dev/null 2>&1; then
                        echo -e "  ${GREEN}✓${NC} $filename (동일)"
                    else
                        echo -e "  ${YELLOW}~${NC} $filename (수정됨)"
                    fi
                else
                    echo -e "  ${RED}✗${NC} $filename (미설치)"
                fi
            done
        fi
        echo ""
    done
}

# 전체 설치 (비대화형)
install_all() {
    local mode=$1
    local force=$2

    local all_files=()
    for dir in agents commands rules; do
        for f in "$SCRIPT_DIR/$dir"/*.md; do
            [[ -f "$f" ]] && all_files+=("$dir/$(basename "$f")")
        done
    done

    install_selected_files "$mode" "$force" "${all_files[@]}"
}

# 메인 로직
main() {
    local mode="copy"
    local force=""
    local action=""
    local interactive=true

    debug_log "main 시작, 인수: $*"

    # 인수 파싱
    while [[ $# -gt 0 ]]; do
        case $1 in
            -a|--all)
                action="install_all"
                interactive=false
                shift
                ;;
            -l|--link)
                mode="link"
                shift
                ;;
            -c|--copy)
                mode="copy"
                shift
                ;;
            -f|--force)
                force="force"
                shift
                ;;
            -b|--backup)
                force="backup"
                shift
                ;;
            -u|--uninstall)
                action="uninstall"
                interactive=false
                shift
                ;;
            -s|--status)
                action="status"
                interactive=false
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            -d|--debug)
                DEBUG=1
                shift
                ;;
            --no-debug)
                DEBUG=0
                shift
                ;;
            *)
                echo -e "${RED}알 수 없는 옵션: $1${NC}"
                usage
                exit 1
                ;;
        esac
    done

    # 비대화형 모드
    if [[ "$interactive" == false ]]; then
        case $action in
            install_all) install_all "$mode" "$force" ;;
            uninstall) uninstall_files agents commands rules ;;
            status) check_status ;;
        esac
        exit 0
    fi

    # 대화형 TUI 모드
    print_header

    if [[ "$HAS_GUM" == true ]]; then
        debug_log "gum 모드로 시작"
        gum_main_menu
    else
        echo -e "${YELLOW}팁: 'gum'을 설치하면 더 나은 UI를 사용할 수 있습니다.${NC}"
        echo -e "${YELLOW}    brew install gum${NC}"
        echo ""
        debug_log "bash 모드로 시작"
        bash_main_menu
    fi
}

main "$@"
