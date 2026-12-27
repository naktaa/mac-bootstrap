ObjC.import('Foundation');

// 저장된 앱 단축키(NSUserKeyEquivalents)를 실행 중인 앱에 알린다.
// 시스템 설정의 앱 단축키 화면이 보내는 것과 같은 형식이다:
// userInfo = { 앱 Bundle ID: 그 앱의 단축키 전체 }

function run(arguments) {
  if (arguments.length !== 1) {
    throw new Error('사용법: app-shortcuts.js <앱 Bundle ID>');
  }
  const bundleId = $(String(arguments[0]));
  const reference = $.CFPreferencesCopyAppValue($('NSUserKeyEquivalents'), bundleId);
  const shortcuts = ObjC.castRefToObject(reference);
  if (shortcuts.isNil()) {
    throw new Error('저장된 앱 단축키가 없습니다.');
  }

  $.NSDistributedNotificationCenter.defaultCenter
    .postNotificationNameObjectUserInfoDeliverImmediately(
      $('com.apple.userkeyequivalentsdidchange'),
      $(),
      $.NSDictionary.dictionaryWithObjectForKey(shortcuts, bundleId),
      true
    );
  return 'notified';
}
