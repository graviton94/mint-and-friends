import 'package:flutter/widgets.dart';

import '../services/audio_service.dart';

/// 이 화면에 보이는 정원의 배경 음악 (D-415). 화면이 닫히면 아래 화면의 곡으로 돌아간다.
class MusicPlace extends StatefulWidget {
  const MusicPlace({super.key, required this.id, required this.child});

  /// 보이는 정원 (AreaDef.id). 졸업 정원은 깔아 둔 배경.
  final String id;
  final Widget child;

  @override
  State<MusicPlace> createState() => _MusicPlaceState();
}

class _MusicPlaceState extends State<MusicPlace> {
  @override
  void initState() {
    super.initState();
    AudioService.instance.place(this, widget.id);
  }

  @override
  void didUpdateWidget(MusicPlace old) {
    super.didUpdateWidget(old);
    AudioService.instance.place(this, widget.id);
  }

  @override
  void dispose() {
    AudioService.instance.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
