#!/bin/zsh

# ==========================================================
# mac-bootstrap 개인 설정
#
# 이 파일에는 저장소에 공개해도 되는 기본값만 둔다.
# 이름·이메일처럼 개인별로 바꾸고 싶은 값은
# config.local.sh.example을 config.local.sh로 복사해 설정한다.
# ==========================================================

# Windows와 같은 휠 방향을 사용하기 위해 자연스러운 스크롤을 끈다.
NATURAL_SCROLLING=false

# 키를 누르고 있을 때 반복되는 속도다. 숫자가 작을수록 빠르다.
# 2는 macOS 설정 UI의 가장 빠른 단계에 가까운 값이다.
KEY_REPEAT=2

# 키를 누른 뒤 반복 입력이 시작될 때까지의 지연이다.
# 숫자가 작을수록 반복이 빨리 시작되며, 15는 UI의 짧은 지연에 가깝다.
INITIAL_KEY_REPEAT=15

# 키보드 텍스트 입력 설정의 "자동으로 대문자 시작"을 끈다.
AUTOMATIC_CAPITALIZATION=false

# 디스플레이 설정의 "자동으로 밝기 조절"을 끈다. false면 현재 상태를 유지한다.
DISABLE_AUTO_BRIGHTNESS=true

# 내장 화면 밝기를 0~100%로 설정한다. 빈 문자열이면 현재 밝기를 유지한다.
DISPLAY_BRIGHTNESS_PERCENT=90

# 구름 입력기가 이미 설치된 경우 두벌식 입력 소스를 추가한다.
CONFIGURE_GUREUM_HAN2=true

# Caps Lock을 fn(지구본) 키로 바꾸고 fn의 동작을 입력 소스 변경으로 설정한다.
# Caps Lock 본래의 대문자 잠금 기능은 사용하지 않는다.
CONFIGURE_CAPS_LOCK_INPUT_SWITCH=true

# Caps Lock(fn) 연타로 받아쓰기 활성화 안내가 뜨지 않도록 단축키를 해제한다.
# 해제 값을 저장하지 못하면 Control-Option-Shift-Command-F12로 변경을 시도한다.
DISABLE_DICTATION_SHORTCUT=true

# Spotlight 검색(Command-Space)과 Finder 검색 창
# (Option-Command-Space) 단축키를 비활성화한다.
DISABLE_SPOTLIGHT_SHORTCUTS=true

# 선택한 화면 영역을 클립보드에 복사하는 단축키를 Control-Shift-S로 설정한다.
CONFIGURE_SCREENSHOT_CLIPBOARD_SHORTCUT=true

# Chrome의 뒤로·앞으로 메뉴 단축키를 Control-A, Control-S로 설정한다.
# 메뉴 이름으로 연결되므로 Chrome이 한국어일 때만 동작한다.
CONFIGURE_CHROME_NAVIGATION_SHORTCUTS=true

# 관리되는 zsh 설정을 ~/.zshrc에서 불러오도록 구성한다.
MANAGE_ZSH=true

# 성공한 대화형 Terminal 실행 후 새 로그인 zsh로 자동 진입한다.
# 새 셸에서 exit하면 setup을 실행했던 부모 셸로 돌아간다.
RELOAD_ZSH_AFTER_SETUP=true

# 관리되는 Vim 설정을 ~/.vimrc에서 불러오도록 구성한다.
MANAGE_VIM=true

# 아래 두 값을 본인 이름과 이메일로 바꾸면 setup이 Git global 설정에 적용한다.
# 빈 문자열이면 기존 Git 설정을 유지한다.
GIT_USER_NAME="nakta-cody"
GIT_USER_EMAIL="moneydon77@naver.com"
GIT_DEFAULT_BRANCH="main"
