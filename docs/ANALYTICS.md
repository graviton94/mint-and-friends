# 행동 분석 준비 (D-118)

GA 속성 565225845 (Firebase `mintandfriends-3bb24`). 테스트 기기(Play 사전 보고서 · Test Lab)는 수집을 끈다.
분석 요약: Actions → Insights. GA 설정(맞춤 측정기준 · 보관 14개월 · BigQuery): Actions → Analytics setup (apply=true).

## 질문별로 볼 이벤트

| 질문 | 이벤트 · 속성 |
|---|---|
| 첫날 어디서 떠나나 | `funnel_*` (login_view → login_ok → home_view → first_spawn → first_merge → first_order), `tutorial_step` |
| 며칠 남나 (D1 · D7 · D30) | Firebase 자동 `first_open` · `session_start` + 코호트, `daily_snapshot` |
| 어느 레벨 · 구역에서 멈추나 | `level_up`, `area_complete`, `decor_place`, 사용자 속성 `player_level` · `area` |
| 막히는 순간 | `energy_empty`, `orders_done`(하루 한도 다 씀, 시각), `ad_unavailable` |
| 하루 몇 번 오나 | `session_start`(자동), `event_quest` kind=visit |
| 경제 흐름 | `daily_snapshot`(다이아 · 별 · 에너지 · 코인 자릿수 · 저금통), `gems_spend`(소비처), `spend_virtual_currency` |
| 무엇을 쓰나 | `upgrade_buy` · `upgrade_max`, `boost_on`, `market_buy`, `coin_pack`, `vault_buy`, `menu_tap`, `discover` |
| 결제 퍼널 | `shop_open` → `offer_view`(id · from) → `iap_begin` → `iap_purchase`(krw) / `iap_cancel` / `iap_error` |
| 매출 · ARPU · LTV | Firebase 표준 `purchase`(KRW 값), 광고 `ad_impression`(AdMob 추정 수익), 사용자 속성 `payer` |
| 결제 묶음 | `piggy_ready` · `piggy_full` · `piggy_break`, `energy_bundle`, `milestone_open` · `milestone_bundle`, `special_set` · `outfit_set` · `outfit_buy` (옷 가게 한 벌) |
| 월간 이벤트 | `event_open`, `event_quest`, `event_step`, `event_claim`, `event_pass`, 사용자 속성 `event_pass` |
| 광고 | `ad_reward`(kind = 자리), `ad_impression` |
| 공유 · 초대 | `share_open` · `share_done`, `invite_applied` · `invite_reward` |
| 친구 사진관 | `studio_open`(from) → `studio_try`(없는 옷 입어보기) · `studio_shot`(bg · friends · outfits) → `photo_save`(ok) · `share_done`(kind photo) |
| 환불 | `refund_revoke` |
| 대표 정원 (D-293) | `showcase_set` (kind = follow 지금 구역 · past 지난 구역 · field 졸업 정원 · event 이벤트 정원, area 1부터 · 이벤트는 보기 번호, run 회차, level) |
| 끝까지 가는 길 (D-433 ~ D-437, 1.4.0부터) | `stage_fx`(area · run), `bloom`(n 몇 번째 물 · run), `ending`(days 논 날 수 · run). `n` · `run` · `days` 는 GA 화면에서 따로 나눠 보지 못하고 BigQuery 에서 본다 |

사용자 속성: `payer` · `pass`(none · timed · sub) · `lang` · `renew` · `area` · `player_level` · `event_pass`.

## 단위가 바뀐 값 (비교할 때 주의)
| 값 | 바뀐 때 | 내용 |
|---|---|---|
| `renew` 이벤트의 `seeds` · 저장의 `seedsT` | 1094 (D-268, 12-17) | 황금 씨앗 단위가 5배로 잘게. 1093 이하 값 × 5 = 지금 값. 기간을 나눠 보거나 옛 값에 5를 곱해 비교 |

## GA 설정 상태 (11-28)
- 맞춤 측정기준 38개 등록 완료 (이벤트 매개변수 31 + 사용자 속성 7). 새 매개변수를 쓰면 tool/ga_setup.py 목록에 넣고 Actions → Analytics setup.
- 이벤트 데이터 보관 14개월 완료.
- BigQuery 일일 내보내기 연결 완료 (GA 화면에서 연결, 11-28). 데이터는 다음 날부터 analytics_565225845 데이터셋에 쌓인다.
