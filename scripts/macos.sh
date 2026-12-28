#!/bin/zsh

print_environment() {
  product_version="$(/usr/bin/sw_vers -productVersion 2>/dev/null || printf '알 수 없음')"
  build_version="$(/usr/bin/sw_vers -buildVersion 2>/dev/null || printf '알 수 없음')"
  architecture="$(/usr/bin/uname -m)"
  current_user="$(/usr/bin/id -un)"
  host_name="$(/usr/sbin/scutil --get ComputerName 2>/dev/null || /bin/hostname)"

  printf '%b%s%b\n' "$COLOR_BOLD" "━━━━━━━━━━━━━━━━━━━━ macOS Bootstrap ━━━━━━━━━━━━━━━━━━━━" "$COLOR_RESET"
  printf '  User          %s\n' "$current_user"
  printf '  macOS         %s (%s)\n' "$product_version" "$build_version"
  printf '  Architecture  %s\n' "$architecture"
  printf '  Host          %s\n' "$host_name"
}

configure_core_macos() {
  section "마우스와 키보드"

  # 자연스러운 스크롤은 전역 설정이므로 연결된 마우스와 트랙패드에
  # 같은 방향으로 적용된다. false면 Windows와 같은 휠 방향이다.
  apply_default_bool NSGlobalDomain com.apple.swipescrolldirection \
    "$NATURAL_SCROLLING" "자연스러운 스크롤"

  # KeyRepeat와 InitialKeyRepeat는 숫자가 작을수록 빠르다.
  # 설정 후 새로 실행하는 앱부터 반영되며 로그아웃 후에는 전체에 반영된다.
  apply_default_number NSGlobalDomain KeyRepeat "$KEY_REPEAT" -int \
    "키 반복 속도"
  apply_default_number NSGlobalDomain InitialKeyRepeat "$INITIAL_KEY_REPEAT" -int \
    "반복 입력 시작 지연"

  # 시스템 설정 > 키보드 > 텍스트 입력 > 편집의
  # "자동으로 대문자 시작" 체크박스를 제어한다.
  apply_default_bool NSGlobalDomain NSAutomaticCapitalizationEnabled \
    "$AUTOMATIC_CAPITALIZATION" "자동으로 대문자 시작"
}

disable_auto_brightness() {
  if ! is_true "$DISABLE_AUTO_BRIGHTNESS"; then
    log_skip "자동으로 밝기 조절: config에서 유지"
    return 0
  fi
  if [ ! -x /usr/bin/swift ]; then
    log_warn "Swift를 사용할 수 없어 자동으로 밝기 조절을 끄지 못했습니다."
    return 0
  fi

  local helper="$SCRIPT_DIR/scripts/helpers/display-brightness.swift"
  local result
  result="$(/usr/bin/swift "$helper" auto-status 2>&1)"
  if [ "$?" -ne 0 ]; then
    log_warn "자동으로 밝기 조절 확인 실패: $result"
    return 0
  fi
  case "${result##*$'\n'}" in
    off) log_done "자동으로 밝기 조절: 끔"; return 0 ;;
    unsupported) log_skip "자동으로 밝기 조절: 지원하지 않는 화면"; return 0 ;;
  esac
  log_change "자동으로 밝기 조절: 켬 -> 끔"
  [ "$DRY_RUN" -eq 0 ] || return 0
  result="$(/usr/bin/swift "$helper" auto-off 2>&1)"
  if [ "$?" -ne 0 ]; then
    log_warn "자동으로 밝기 조절 끄기 실패: $result"
  else
    log_ok "자동으로 밝기 조절 끔 적용 확인"
  fi
}

configure_display_brightness() {
  section "화면 밝기"

  # 자동 조절이 켜져 있으면 지정한 밝기가 다시 바뀌므로 먼저 끈다.
  disable_auto_brightness

  if [ -z "$DISPLAY_BRIGHTNESS_PERCENT" ]; then
    log_skip "화면 밝기: config에서 유지"
    return 0
  fi
  if [ ! -x /usr/bin/swift ]; then
    log_warn "Swift를 사용할 수 없어 화면 밝기를 설정하지 못했습니다."
    return 0
  fi

  local helper="$SCRIPT_DIR/scripts/helpers/display-brightness.swift"
  local result
  result="$(/usr/bin/swift "$helper" status 2>&1)"
  if [ "$?" -ne 0 ]; then
    log_warn "화면 밝기 확인 실패: $result"
    return 0
  fi
  local current="${result##*$'\n'}"
  if numeric_equal "$current" "$DISPLAY_BRIGHTNESS_PERCENT"; then
    log_done "내장 화면 밝기: ${DISPLAY_BRIGHTNESS_PERCENT}%"
    return 0
  fi
  log_change "내장 화면 밝기: ${current}% -> ${DISPLAY_BRIGHTNESS_PERCENT}%"
  [ "$DRY_RUN" -eq 0 ] || return 0
  result="$(/usr/bin/swift "$helper" set "$DISPLAY_BRIGHTNESS_PERCENT" 2>&1)"
  if [ "$?" -ne 0 ]; then
    log_warn "화면 밝기 설정 실패: $result"
  else
    log_ok "내장 화면 밝기 ${DISPLAY_BRIGHTNESS_PERCENT}% 적용 확인"
  fi
}

apply_system_changes() {
  # 이번 실행에서 바뀐 시스템 설정이 없으면 섹션 자체를 출력하지 않는다.
  if [ "$SYSTEM_SETTINGS_CHANGED" -eq 0 ] && [ "$SHORTCUTS_CHANGED" -eq 0 ]; then
    return 0
  fi

  section "설정 반영"

  if [ "$DRY_RUN" -eq 1 ]; then
    log_change "실제 실행에서는 변경한 키보드·마우스·단축키 설정의 즉시 반영을 시도합니다."
    return 0
  fi

  log_change "변경한 키보드·마우스·단축키 설정을 즉시 반영합니다."
  activation_tool="/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings"
  if [ ! -x "$activation_tool" ]; then
    log_warn "시스템 설정 즉시 활성화 도구를 사용할 수 없습니다. 로그아웃 후 확실히 반영됩니다."
    return 0
  fi

  activation_output="$("$activation_tool" -u 2>&1)"
  activation_status=$?
  if [ "$activation_status" -ne 0 ]; then
    log_warn "시스템 설정 즉시 활성화 도구 실행에 실패했습니다. 로그아웃 후 확실히 반영됩니다."
    return 0
  fi

  if [ "$SHORTCUTS_CHANGED" -eq 1 ] && \
     printf '%s\n' "$activation_output" | /usr/bin/grep -Eq 'CGSSetSymbolic.*failed\('; then
    log_warn "키보드·마우스 설정 갱신은 실행했지만 단축키 즉시 활성화에 실패했습니다. 로그아웃 후 반영됩니다."
    return 0
  fi

  log_ok "설정 활성화 도구 실행 완료"
}
