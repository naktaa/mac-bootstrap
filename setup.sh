#!/bin/zsh

# mac-bootstrap의 단일 진입점이다.
# 기능별 스크립트를 불러오고, 한 항목이 실패해도 다음 항목을 계속 실행한다.

SCRIPT_DIR="$(CDPATH= cd -- "$(/usr/bin/dirname -- "$0")" && /bin/pwd -P)"
DRY_RUN=0
NO_RELOAD_SHELL=0

usage() {
  cat <<'EOF'
사용법: ./setup.sh [--dry-run] [--no-reload-shell] [--help]

  --dry-run  실제 파일과 시스템 설정을 변경하지 않고 예정 작업만 출력
  --no-reload-shell  설정 적용 후 새 zsh를 실행하지 않음
  --help     도움말 출력
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --no-reload-shell) NO_RELOAD_SHELL=1 ;;
    --help|-h) usage; exit 0 ;;
    *) printf '✖ 알 수 없는 옵션: %s\n' "$1" >&2; usage; exit 2 ;;
  esac
  shift
done

# zsh에서 미일치 glob이 오류가 되지 않도록 한다.
if [ -n "${ZSH_VERSION:-}" ]; then
  setopt NULL_GLOB
  setopt PIPE_FAIL
fi

. "$SCRIPT_DIR/lib/common.sh"
. "$SCRIPT_DIR/config.sh"
if [ -f "$SCRIPT_DIR/config.local.sh" ]; then
  . "$SCRIPT_DIR/config.local.sh"
fi

. "$SCRIPT_DIR/scripts/macos.sh"
. "$SCRIPT_DIR/scripts/input.sh"
. "$SCRIPT_DIR/scripts/shell-git.sh"
. "$SCRIPT_DIR/scripts/ssh.sh"

validate_config() {
  validation_failed=0

  for entry in \
    "NATURAL_SCROLLING:$NATURAL_SCROLLING" \
    "AUTOMATIC_CAPITALIZATION:$AUTOMATIC_CAPITALIZATION" \
    "DISABLE_AUTO_BRIGHTNESS:$DISABLE_AUTO_BRIGHTNESS" \
    "CONFIGURE_GUREUM_HAN2:$CONFIGURE_GUREUM_HAN2" \
    "CONFIGURE_CAPS_LOCK_INPUT_SWITCH:$CONFIGURE_CAPS_LOCK_INPUT_SWITCH" \
    "DISABLE_DICTATION_SHORTCUT:$DISABLE_DICTATION_SHORTCUT" \
    "DISABLE_SPOTLIGHT_SHORTCUTS:$DISABLE_SPOTLIGHT_SHORTCUTS" \
    "CONFIGURE_SCREENSHOT_CLIPBOARD_SHORTCUT:$CONFIGURE_SCREENSHOT_CLIPBOARD_SHORTCUT" \
    "CONFIGURE_CHROME_NAVIGATION_SHORTCUTS:$CONFIGURE_CHROME_NAVIGATION_SHORTCUTS" \
    "MANAGE_ZSH:$MANAGE_ZSH" \
    "RELOAD_ZSH_AFTER_SETUP:$RELOAD_ZSH_AFTER_SETUP" \
    "MANAGE_VIM:$MANAGE_VIM"
  do
    name="${entry%%:*}"
    value="${entry#*:}"
    validate_boolean "$name" "$value" || validation_failed=1
  done

  validate_integer "KEY_REPEAT" "$KEY_REPEAT" || validation_failed=1
  validate_integer "INITIAL_KEY_REPEAT" "$INITIAL_KEY_REPEAT" || validation_failed=1
  if [ -n "$DISPLAY_BRIGHTNESS_PERCENT" ]; then
    if ! validate_integer "DISPLAY_BRIGHTNESS_PERCENT" "$DISPLAY_BRIGHTNESS_PERCENT"; then
      validation_failed=1
    elif [ "$DISPLAY_BRIGHTNESS_PERCENT" -gt 100 ]; then
      log_error "DISPLAY_BRIGHTNESS_PERCENT는 0~100이어야 합니다."
      validation_failed=1
    fi
  fi

  [ "$validation_failed" -eq 0 ]
}

if [ "$(/usr/bin/uname -s)" != "Darwin" ]; then
  log_error "이 스크립트는 macOS에서만 실행할 수 있습니다."
  print_summary
  exit 1
fi

if ! validate_config; then
  printf '\n  설정값 오류를 수정한 뒤 다시 실행하세요.\n' >&2
  print_summary
  exit 2
fi

print_environment
if [ "$DRY_RUN" -eq 1 ]; then
  printf '\n  %b➜ DRY RUN: 실제 시스템과 사용자 파일을 변경하지 않습니다.%b\n' \
    "$COLOR_CYAN" "$COLOR_RESET"
fi

configure_core_macos
configure_display_brightness
configure_input_environment
configure_shell
configure_vim
configure_git
configure_github_ssh
apply_system_changes

print_summary

if [ "$ERROR_COUNT" -gt 0 ]; then
  exit 1
fi
if [ "$DRY_RUN" -eq 0 ] && [ "$NO_RELOAD_SHELL" -eq 0 ] && \
   is_true "$MANAGE_ZSH" && is_true "$RELOAD_ZSH_AFTER_SETUP" && \
   [ -t 0 ] && [ -t 1 ]; then
  printf '\n  새 로그인 zsh를 시작합니다. exit하면 이전 셸로 돌아갑니다.\n\n'
  exec /bin/zsh -l
fi
exit 0
