// 시안: 정원 시간대 · 날씨 (?s=sky&k=day|evening|night|rain|snow)
// 규칙은 lib/game/sky.dart, 연출은 lib/ui/garden/sky_layer.dart. 여기서는 정해진 하늘로 켜기만 한다.
import 'ui/garden/garden_scene.dart';
import 'game/sky.dart';

/// 로딩 팁 · 아이템 설명에 가끔 섞는 소문 (보너스는 1~5%, 숫자로는 안 보여 준다)
const skyRumors = {
  'day': '한낮의 햇살을 받으면\n사과가 더 빨갛게 익는다는 소문이 있어요',
  'evening': '노을 질 무렵엔 간식 냄새가\n더 멀리 퍼진다는 소문이 있어요',
  'night': '별빛 언덕의 밤에는 별가루가\n유난히 많이 모인다는 소문이 있어요',
  'rain': '비 오는 날에는 꽃이 더 잘 자란다는\n소문이 있어요',
  'snow': '눈 오는 날 마시는 차는\n더 따뜻하다는 소문이 있어요',
};

void mockSkyInit(String kind) {
  GardenScene.debugSky = Sky.values.firstWhere(
    (s) => s.name == kind,
    orElse: () => Sky.night,
  );
}
