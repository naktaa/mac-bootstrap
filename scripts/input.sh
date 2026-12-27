#!/bin/zsh

CAPS_LOCK_HELPER="$SCRIPT_DIR/scripts/helpers/caps-lock-fn.js"
HOTKEY_HELPER="$SCRIPT_DIR/scripts/helpers/symbolic-hotkeys.js"
GUREUM_HELPER="$SCRIPT_DIR/scripts/helpers/gureum-input-source.swift"
APP_SHORTCUTS_HELPER="$SCRIPT_DIR/scripts/helpers/app-shortcuts.js"
HOTKEYS_BACKED_UP=0

# USB HID usage 값. imac-setup과 같은 Caps Lock -> fn(지구본) 매핑이다.
CAPS_LOCK_HID_USAGE=30064771129
FN_HID_USAGE=1095216660483

configure_gureum_han2() {
  if ! is_true "$CONFIGURE_GUREUM_HAN2"; then
    log_skip "구름 두벌식 입력 소스: config에서 유지"
    return 0
  fi

  if [ ! -x /usr/bin/swift ]; then
    log_warn "Swift를 사용할 수 없어 구름 두벌식 입력 소스를 등록하지 못했습니다. Xcode Command Line Tools를 확인하세요."
    return 0
  fi

  source_state="$(/usr/bin/swift "$GUREUM_HELPER" status 2>&1)"
  source_status=$?
  if [ "$source_status" -ne 0 ]; then
    log_warn "구름 두벌식 입력 소스를 확인하지 못했습니다: $source_state"
    return 0
  fi
  source_state="${source_state##*$'\n'}"
  case "$source_state" in
    enabled)
      log_done "구름 입력기와 두벌식 입력 소스: 활성화됨"
      return 0
      ;;
    missing)
      log_warn "구름 입력기가 설치되지 않았거나 macOS에 등록되지 않았습니다. 구름 설치 후 다시 실행하세요."
      return 0
      ;;
    disabled|unregistered) ;;
    *)
      log_warn "구름 두벌식 입력 소스 상태를 해석하지 못했습니다: $source_state"
      return 0
      ;;
  esac

  log_change "구름 입력기와 두벌식 입력 소스를 순서대로 활성화합니다."
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi

  backup_defaults_domain com.apple.HIToolbox hitoolbox-before-gureum.plist || return 0
  source_state="$(/usr/bin/swift "$GUREUM_HELPER" enable 2>&1)"
  source_status=$?
  if [ "$source_status" -ne 0 ]; then
    log_warn "구름 두벌식 입력 소스를 추가하지 못했습니다: $source_state"
    return 0
  fi
  source_state="${source_state##*$'\n'}"
  if [ "$source_state" = "enabled" ]; then
    log_ok "구름 입력기와 두벌식 활성화 요청 완료"
  else
    log_warn "구름 입력기와 두벌식 활성화 명령의 결과를 해석하지 못했습니다: $source_state"
  fi
}

inspect_hotkeys() {
  /usr/bin/osascript -l JavaScript "$HOTKEY_HELPER" inspect 2>&1
}

ensure_hotkey_backup() {
  if [ "$HOTKEYS_BACKED_UP" -eq 1 ]; then
    return 0
  fi
  backup_defaults_domain com.apple.symbolichotkeys symbolic-hotkeys.plist || return 1
  HOTKEYS_BACKED_UP=1
}

list_keyboards() {
  /usr/sbin/ioreg -r -c IOHIDInterface -l -w 0 2>/dev/null | /usr/bin/awk '
    /^\+-o/               { flush(); vendor=""; product=""; country=""; keyboard=0 }
    /"VendorID" =/        { vendor = $NF }
    /"ProductID" =/       { product = $NF }
    /"CountryCode" =/     { country = $NF }
    /"PrimaryUsage" = 6$/ { keyboard = 1 }
    /"DeviceUsagePage"=1,"DeviceUsage"=6[},]/ { keyboard = 1 }
    END { flush() }
    function flush() {
      if (keyboard && vendor != "" && product != "") {
        print vendor "-" product "-" (country == "" ? 0 : country)
      }
    }
  ' | /usr/bin/sort -u
}

caps_lock_mapping_is_saved() {
  keyboard_id="$1"
  mapping_key="com.apple.keyboard.modifiermapping.$keyboard_id"
  mapping_state="$(/usr/bin/defaults -currentHost read -g "$mapping_key" 2>/dev/null)" || return 1
  printf '%s\n' "$mapping_state" | /usr/bin/grep -Fq \
    "HIDKeyboardModifierMappingSrc = $CAPS_LOCK_HID_USAGE;" || return 1
  printf '%s\n' "$mapping_state" | /usr/bin/grep -Fq \
    "HIDKeyboardModifierMappingDst = $FN_HID_USAGE;"
}

configure_caps_lock_input_switch() {
  if ! is_true "$CONFIGURE_CAPS_LOCK_INPUT_SWITCH"; then
    log_skip "Caps Lock 입력 소스 전환: config에서 비활성화"
    return 0
  fi

  keyboards="$(list_keyboards)"
  if [ -z "$keyboards" ]; then
    keyboards="1452-591-0"
    log_warn "연결된 키보드를 찾지 못해 Apple Magic Keyboard 기본 식별자를 사용합니다."
  fi

  fn_usage_ok=0
  if default_read com.apple.HIToolbox AppleFnUsageType && [ "$DEFAULT_VALUE" = "1" ]; then
    fn_usage_ok=1
  fi

  mappings_ok=1
  for keyboard_id in $keyboards; do
    caps_lock_mapping_is_saved "$keyboard_id" || mappings_ok=0
  done

  if [ "$fn_usage_ok" -eq 1 ] && [ "$mappings_ok" -eq 1 ]; then
    log_done "Caps Lock 입력 소스 전환: 설정됨"
    return 0
  fi

  log_change "Caps Lock을 fn(지구본)으로 바꾸고 입력 소스 전환에 사용합니다."
  SYSTEM_SETTINGS_CHANGED=1
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi

  if [ "$fn_usage_ok" -ne 1 ]; then
    backup_defaults_domain com.apple.HIToolbox hitoolbox-before-caps-lock.plist || return 0
    if ! /usr/bin/defaults write com.apple.HIToolbox AppleFnUsageType -int 1; then
      log_error "fn 키 동작을 입력 소스 변경으로 설정하지 못했습니다."
      return 1
    fi
  fi

  if [ "$mappings_ok" -ne 1 ]; then
    backup_current_host_defaults_domain NSGlobalDomain current-host-global-preferences.plist || return 0
    mapping_pair="<dict><key>HIDKeyboardModifierMappingSrc</key><integer>$CAPS_LOCK_HID_USAGE</integer><key>HIDKeyboardModifierMappingDst</key><integer>$FN_HID_USAGE</integer></dict>"
    for keyboard_id in $keyboards; do
      mapping_key="com.apple.keyboard.modifiermapping.$keyboard_id"
      if ! /usr/bin/defaults -currentHost write -g "$mapping_key" -array "$mapping_pair"; then
        log_error "Caps Lock 매핑을 저장하지 못했습니다: $keyboard_id"
        return 1
      fi
    done
  fi

  applied_count="$(/usr/bin/osascript -l JavaScript "$CAPS_LOCK_HELPER" \
    "$CAPS_LOCK_HID_USAGE" "$FN_HID_USAGE" 2>/dev/null)"
  apply_status=$?
  if [ "$apply_status" -ne 0 ] || [ "${applied_count:-0}" -le 0 ] 2>/dev/null; then
    log_warn "Caps Lock 매핑을 즉시 적용하지 못했습니다. 로그아웃 후 다시 로그인하면 적용됩니다."
  else
    log_ok "연결된 키보드 ${applied_count}개 서비스에 Caps Lock 매핑 즉시 적용"
  fi

  verified=1
  if ! default_read com.apple.HIToolbox AppleFnUsageType || [ "$DEFAULT_VALUE" != "1" ]; then
    verified=0
  fi
  for keyboard_id in $keyboards; do
    caps_lock_mapping_is_saved "$keyboard_id" || verified=0
  done

  if [ "$verified" -eq 1 ]; then
    log_ok "Caps Lock -> fn -> 입력 소스 변경 설정 저장 확인"
  else
    log_warn "Caps Lock 입력 소스 전환 설정을 저장한 뒤 다시 확인하지 못했습니다."
  fi
}

configure_dictation_shortcut() {
  if ! is_true "$DISABLE_DICTATION_SHORTCUT"; then
    log_skip "받아쓰기 단축키: config에서 유지"
    return 0
  fi
  local state="$1"
  local auto_enable_ok=0
  if default_read com.apple.HIToolbox AppleDictationAutoEnable && [ "$DEFAULT_VALUE" = "0" ]; then
    auto_enable_ok=1
  fi
  if [ "$auto_enable_ok" -eq 1 ] && \
     printf '%s\n' "$state" | /usr/bin/grep -Fqx 'DICTATION_ENABLED=false'; then
    log_done "받아쓰기 단축키와 활성화 안내: 해제됨"
    return 0
  fi

  log_change "받아쓰기 단축키와 fn 연타 활성화 안내를 해제합니다."
  [ "$DRY_RUN" -eq 0 ] || return 0
  ensure_hotkey_backup || return 0
  backup_defaults_domain com.apple.HIToolbox hitoolbox-before-dictation.plist || return 0
  SHORTCUTS_CHANGED=1

  if [ "$auto_enable_ok" -eq 0 ]; then
    if ! /usr/bin/defaults write com.apple.HIToolbox AppleDictationAutoEnable -int 0; then
      log_warn "받아쓰기 자동 활성화 안내 설정을 저장하지 못했습니다."
    fi
  fi

  local result
  result="$(/usr/bin/osascript -l JavaScript "$HOTKEY_HELPER" disable-dictation 2>&1)"
  if [ "$?" -eq 0 ] && \
     printf '%s\n' "$result" | /usr/bin/grep -Fqx 'DICTATION_ENABLED=false'; then
    log_ok "받아쓰기 단축키 해제 저장 확인"
  else
    log_warn "받아쓰기 단축키 해제를 확인하지 못해 대체 조합으로 변경합니다: $result"
    result="$(/usr/bin/osascript -l JavaScript "$HOTKEY_HELPER" fallback-dictation 2>&1)"
    if [ "$?" -eq 0 ] && \
       printf '%s\n' "$result" | /usr/bin/grep -Fqx 'DICTATION_ENABLED=true' && \
       printf '%s\n' "$result" | /usr/bin/grep -Fqx 'DICTATION_TYPE=standard' && \
       printf '%s\n' "$result" | /usr/bin/grep -Fqx 'DICTATION_PARAMETERS=65535,111,1966080'; then
      log_ok "받아쓰기 단축키: Control-Option-Shift-Command-F12 저장 확인"
    else
      log_error "받아쓰기 단축키 해제와 대체 조합 설정에 실패했습니다: $result"
    fi
  fi
  if default_read com.apple.HIToolbox AppleDictationAutoEnable && [ "$DEFAULT_VALUE" = "0" ]; then
    log_ok "받아쓰기 자동 활성화 안내 해제 저장 확인"
  else
    log_warn "받아쓰기 자동 활성화 안내 해제를 확인하지 못했습니다."
  fi
}

configure_spotlight_shortcuts() {
  if ! is_true "$DISABLE_SPOTLIGHT_SHORTCUTS"; then
    log_skip "Spotlight 단축키: config에서 유지"
    return 0
  fi

  hotkey_state="$1"
  spotlight64_ok=0
  spotlight65_ok=0
  printf '%s\n' "$hotkey_state" | /usr/bin/grep -Eq '^SPOTLIGHT_64_ENABLED=(false|missing)$' && spotlight64_ok=1
  printf '%s\n' "$hotkey_state" | /usr/bin/grep -Eq '^SPOTLIGHT_65_ENABLED=(false|missing)$' && spotlight65_ok=1

  if [ "$spotlight64_ok" -eq 1 ] && [ "$spotlight65_ok" -eq 1 ]; then
    log_done "Spotlight 단축키: 모두 비활성화됨"
    return 0
  fi

  spotlight64_expected=false
  spotlight65_expected=false
  printf '%s\n' "$hotkey_state" | /usr/bin/grep -Fqx 'SPOTLIGHT_64_ENABLED=missing' && spotlight64_expected=missing
  printf '%s\n' "$hotkey_state" | /usr/bin/grep -Fqx 'SPOTLIGHT_65_ENABLED=missing' && spotlight65_expected=missing

  log_change "Spotlight의 Command-Space와 Option-Command-Space를 비활성화합니다."
  SHORTCUTS_CHANGED=1
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi

  ensure_hotkey_backup || return 0
  result="$(/usr/bin/osascript -l JavaScript "$HOTKEY_HELPER" disable-spotlight 2>&1)"
  hotkey_apply_status=$?
  if [ "$hotkey_apply_status" -ne 0 ]; then
    log_warn "Spotlight 단축키 자동 설정에 실패했습니다: $result"
    log_warn "시스템 설정 > 키보드 > 키보드 단축키 > Spotlight에서 직접 해제하세요."
    return 0
  fi

  if printf '%s\n' "$result" | /usr/bin/grep -Fqx "SPOTLIGHT_64_ENABLED=$spotlight64_expected" && \
     printf '%s\n' "$result" | /usr/bin/grep -Fqx "SPOTLIGHT_65_ENABLED=$spotlight65_expected"; then
    log_ok "Spotlight 단축키 비활성화 확인"
  else
    log_warn "Spotlight 값을 저장했지만 즉시 확인하지 못했습니다."
  fi
}

configure_screenshot_clipboard_shortcut() {
  if ! is_true "$CONFIGURE_SCREENSHOT_CLIPBOARD_SHORTCUT"; then
    log_skip "선택 영역 스크린샷 클립보드 단축키: config에서 유지"
    return 0
  fi

  hotkey_state="$1"
  if printf '%s\n' "$hotkey_state" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_ENABLED=true' && \
     printf '%s\n' "$hotkey_state" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_PARAMETERS=115,1,393216' && \
     printf '%s\n' "$hotkey_state" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_TYPE=standard'; then
    log_done "선택 영역 스크린샷 클립보드 단축키: Control-Shift-S"
    return 0
  fi

  log_change "선택 영역 스크린샷 클립보드 단축키를 Control-Shift-S로 설정합니다."
  SHORTCUTS_CHANGED=1
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi

  ensure_hotkey_backup || return 0
  result="$(/usr/bin/osascript -l JavaScript "$HOTKEY_HELPER" configure-screenshot-clipboard 2>&1)"
  hotkey_apply_status=$?
  if [ "$hotkey_apply_status" -ne 0 ]; then
    log_warn "스크린샷 단축키 자동 설정에 실패했습니다: $result"
    log_warn "시스템 설정 > 키보드 > 키보드 단축키 > 스크린샷에서 직접 변경하세요."
    return 0
  fi

  if printf '%s\n' "$result" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_ENABLED=true' && \
     printf '%s\n' "$result" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_PARAMETERS=115,1,393216' && \
     printf '%s\n' "$result" | /usr/bin/grep -Fqx 'SCREENSHOT_CLIPBOARD_TYPE=standard'; then
    log_ok "선택 영역 스크린샷 클립보드 단축키 저장 확인"
  else
    log_warn "스크린샷 단축키 값을 저장했지만 즉시 확인하지 못했습니다."
  fi
}

chrome_shortcut_is_saved() {
  local saved
  saved="$(/usr/bin/defaults export com.google.Chrome - 2>/dev/null | \
    /usr/bin/plutil -extract "NSUserKeyEquivalents.$1" raw -o - - 2>/dev/null)"
  [ "$saved" = "$2" ]
}

chrome_shortcuts_are_saved() {
  # ^는 Control 키를 뜻한다.
  chrome_shortcut_is_saved "뒤로" "^a" && chrome_shortcut_is_saved "앞으로" "^s"
}

# 시스템 설정의 앱 단축키 화면은 이 목록에 있는 앱만 표시한다.
chrome_is_in_app_shortcut_list() {
  /usr/bin/defaults read com.apple.universalaccess com.apple.custommenu.apps 2>/dev/null | \
    /usr/bin/grep -Eq '^ *"?com\.google\.Chrome"?,?$'
}

add_chrome_to_app_shortcut_list() {
  backup_defaults_domain com.apple.universalaccess universalaccess-before-chrome.plist || return 1
  if default_read com.apple.universalaccess com.apple.custommenu.apps; then
    /usr/bin/defaults write com.apple.universalaccess com.apple.custommenu.apps \
      -array-add com.google.Chrome >/dev/null 2>&1
  else
    # NSGlobalDomain은 화면의 "모든 응용 프로그램" 항목이다.
    /usr/bin/defaults write com.apple.universalaccess com.apple.custommenu.apps \
      -array NSGlobalDomain com.google.Chrome >/dev/null 2>&1
  fi
  chrome_is_in_app_shortcut_list
}

configure_chrome_navigation_shortcuts() {
  if ! is_true "$CONFIGURE_CHROME_NAVIGATION_SHORTCUTS"; then
    log_skip "Chrome 뒤로·앞으로 단축키: config에서 유지"
    return 0
  fi

  if chrome_shortcuts_are_saved && chrome_is_in_app_shortcut_list; then
    log_done "Chrome 뒤로·앞으로 단축키: Control-A, Control-S"
    return 0
  fi

  log_change "Chrome 뒤로·앞으로 단축키를 Control-A, Control-S로 설정합니다."
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi

  if ! chrome_shortcuts_are_saved; then
    backup_defaults_domain com.google.Chrome chrome-before-shortcuts.plist || return 0
    # -dict-add는 Chrome에 이미 등록된 다른 단축키를 유지한다.
    if ! /usr/bin/defaults write com.google.Chrome NSUserKeyEquivalents \
      -dict-add "뒤로" "^a" "앞으로" "^s"; then
      log_error "Chrome 단축키를 저장하지 못했습니다."
      return 1
    fi
    if ! chrome_shortcuts_are_saved; then
      log_warn "Chrome 단축키를 저장했지만 확인하지 못했습니다."
      return 0
    fi
  fi
  log_ok "Chrome 단축키 저장 확인"

  if chrome_is_in_app_shortcut_list || add_chrome_to_app_shortcut_list; then
    log_ok "시스템 설정의 앱 단축키 목록에 Chrome 등록 확인"
  else
    log_warn "시스템 설정의 앱 단축키 목록에 Chrome을 등록하지 못했습니다. 화면에는 보이지 않지만 단축키는 저장되어 있습니다."
  fi

  # 저장만 하면 실행 중인 Chrome은 바뀐 단축키를 모른다.
  if /usr/bin/osascript -l JavaScript "$APP_SHORTCUTS_HELPER" com.google.Chrome >/dev/null 2>&1; then
    log_ok "단축키 변경 알림 전송. Chrome이 켜져 있으면 Chrome 창으로 전환할 때 적용됩니다."
  else
    log_warn "실행 중인 Chrome에 단축키 변경을 알리지 못했습니다. Chrome을 완전히 종료한 뒤 다시 여세요."
  fi
}

configure_input_environment() {
  section "한글 입력과 단축키"

  configure_gureum_han2
  configure_chrome_navigation_shortcuts

  if [ ! -x /usr/bin/osascript ]; then
    log_warn "osascript를 사용할 수 없어 입력 환경 자동화를 건너뜁니다."
    return 0
  fi

  configure_caps_lock_input_switch

  hotkey_state="$(inspect_hotkeys)"
  hotkey_status=$?
  if [ "$hotkey_status" -ne 0 ]; then
    log_warn "macOS symbolic hotkey 구조를 읽지 못했습니다: $hotkey_state"
    log_warn "Spotlight와 스크린샷 단축키는 시스템 설정에서 직접 변경하세요."
    return 0
  fi

  configure_spotlight_shortcuts "$hotkey_state"
  configure_screenshot_clipboard_shortcut "$hotkey_state"
  configure_dictation_shortcut "$hotkey_state"
}
