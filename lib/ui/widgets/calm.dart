import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/config.dart';

/// 화면이 잔잔해질 때까지 기다린다 (D-386): 프레임이 [need] 번 이어서 제때 그려지면 끝, 길어야 [max].
/// 앱을 막 켜 그림을 푸는 동안 창을 띄우면 창이 뚝뚝 끊겨 나왔다.
Future<void> calmFrames({
  int need = 4,
  Duration max = const Duration(milliseconds: 2500),
}) async {
  final b = WidgetsBinding.instance;
  final sw = Stopwatch()..start();
  var good = 0, last = 0;
  while (good < need && sw.elapsed < max) {
    b.scheduleFrame();
    // 앱이 뒤에 있으면 프레임이 없다
    await b.endOfFrame.timeout(
      const Duration(milliseconds: 400),
      onTimeout: () {},
    );
    final at = sw.elapsedMilliseconds;
    good = at - last <= 40 ? good + 1 : 0;
    last = at;
  }
}

/// 보상 창의 틀 · 단추 · 아이콘 그림을 미리 풀어 둔다.
void precacheDialog(BuildContext context, List<String> icons) {
  for (final a in [
    for (final f in const ['button_purple', 'button_white', 'rays'])
      Art.frame(f),
    for (final i in icons) Art.icon(i),
    const ArtRef('assets/art/areas/starry_hill_bg.webp', ''),
    ?Art.friendPose(Friends.byId(Friends.starter), 'sleep'),
  ]) {
    if (a.available) precacheImage(AssetImage(a.path), context);
  }
}
