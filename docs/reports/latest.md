# 주간 지표 2026-12-23

```
GA property 565225845, last 7 days
data streams: [('ANDROID_APP_DATA_STREAM', 'io.github.graviton94.mintandfriends', 'io.github.graviton94.mintandfriends')]
realtime (30 min): [('offer_view', '5'), ('upgrade_buy', '5'), ('menu_tap', '3'), ('energy_empty', '2'), ('update_check', '2'), ('user_engagement', '2'), ('boost_end', '1'), ('checkin', '1'), ('decor_place', '1'), ('discover', '1'), ('friend_letter', '1'), ('iap_begin', '1'), ('level_up', '1'), ('milestone_open', '1'), ('offline_view', '1'), ('order_milestone', '1'), ('screen_view', '1'), ('session_start', '1'), ('shop_open', '1'), ('upgrade_max', '1')]

== [봇 제외] 날짜별 진짜 사용자 (앱을 켠 사람)
  date | totalUsers
  20261216 | 8
  20261217 | 7
  20261218 | 9
  20261219 | 6
  20261220 | 6
  20261221 | 12
  20261222 | 6
  20261223 | 3

== [봇 제외] 날짜별 진짜 새 기기 (로그인 화면 처음 본 기기)
  date | totalUsers
  20261216 | 5
  20261217 | 3
  20261218 | 6
  20261219 | 3
  20261220 | 3
  20261221 | 8
  20261222 | 2
  20261223 | 1

== [봇 제외] 나라별 진짜 사용자
  country | totalUsers
  그 외 | 30
  한국 | 6

== [봇 제외] 앱 버전별 진짜 사용자 (보안 2단계 판단, D-222)
  appVersion | totalUsers
  1.1.9 | 29
  1.2.0 | 9
  1.2.1 | 3
  1.2.2 | 2

== [봇 제외] 부스트 (D-246)
  eventName | customEvent:kind | eventCount | totalUsers
  boost_end | lucky | 53 | 6
  boost_end | energy | 47 | 7
  boost_trial | lucky | 38 | 5
  boost_trial | coins | 37 | 5
  boost_end | coins | 36 | 5
  boost_trial | energy | 32 | 4
  boost_reup | lucky | 3 | 2
  boost_reup | coins | 1 | 1

== 날짜별 사용자
  date | activeUsers | newUsers | sessions | averageSessionDuration
  20261216 | 18 | 13 | 47 | 9984.2591983829789
  20261217 | 13 | 8 | 31 | 7686.5133354193549
  20261218 | 17 | 12 | 28 | 983.04057703571436
  20261219 | 10 | 6 | 21 | 1351.3415324761904
  20261220 | 11 | 6 | 18 | 1065.8475121666665
  20261221 | 21 | 16 | 33 | 851.86288978787888
  20261222 | 10 | 5 | 21 | 468.48853485714289
  20261223 | 5 | 3 | 6 | 560.559676

== 앱 버전별 사용자
  appVersion | activeUsers
  1.1.9 | 56
  1.2.0 | 15
  1.0.0 | 5
  1.2.1 | 5
  1.2.2 | 4

== 이벤트 (많은 순)
  eventName | eventCount | totalUsers
  upgrade_buy | 1371 | 7
  menu_tap | 906 | 28
  user_engagement | 555 | 51
  screen_view | 452 | 79
  offer_view | 398 | 6
  ad_impression | 241 | 24
  update_check | 219 | 36
  boost_on | 196 | 7
  session_start | 194 | 78
  energy_empty | 192 | 7
  discover | 187 | 32
  slot_tap | 172 | 6
  tutorial_step | 166 | 29
  decor_place | 154 | 30
  boost_end | 136 | 7
  offline_view | 124 | 7
  shop_open | 112 | 25
  boost_trial | 107 | 5
  quota_ad | 98 | 5
  ad_reward | 91 | 9
  offline_x2 | 88 | 4
  market_buy | 76 | 7
  starter_view | 72 | 23
  first_open | 69 | 69
  style_buy | 68 | 7
  order_milestone | 58 | 5
  tutorial_complete | 58 | 28
  daily_snapshot | 55 | 33
  landmark_up | 51 | 7
  level_up | 50 | 7
  upgrade_max | 42 | 5
  share_open | 33 | 20
  update_later | 33 | 5
  app_remove | 31 | 31
  funnel_login_view | 31 | 31
  tutorial_begin | 30 | 29
  funnel_first_spawn | 29 | 29
  funnel_home_view | 29 | 29
  funnel_login_ok | 29 | 29
  funnel_login_tap | 29 | 29
  funnel_tut_1 | 29 | 29
  funnel_first_merge | 28 | 28
  funnel_tut_2 | 28 | 28
  funnel_tut_3 | 28 | 28
  funnel_tut_99 | 28 | 28
  update_downloaded | 28 | 5
  friend_episode | 27 | 6
  friend_letter | 27 | 7
  funnel_first_order | 27 | 27
  funnel_play_1m | 27 | 27
  checkin | 26 | 8
  update_start | 26 | 4
  funnel_play_3m | 24 | 24
  funnel_tut_4 | 24 | 24
  funnel_tut_5 | 24 | 24
  update_restart | 21 | 4
  funnel_play_5m | 20 | 20
  funnel_play_10m | 19 | 19
  orders_done | 19 | 4
  area_complete | 16 | 6

== 튜토리얼 · 첫 진행 깔때기
  eventName | totalUsers
  first_open | 69
  tutorial_begin | 29
  tutorial_step | 29
  tutorial_complete | 28
  level_up | 7
  area_complete | 6
  orders_done | 4

== 첫 실행 깔때기 (기기마다 한 번 · 한국 | 그 외)
  login_view         1 |    30
  login_tap          1 |    28
  login_ok           1 |    28
  home_view          1 |    28
  tut_1              1 |    28
  tut_2              1 |    27
  tut_3              1 |    27
  tut_4              1 |    23
  tut_5              1 |    23
  tut_99             1 |    27
  first_spawn        1 |    28
  first_merge        1 |    27
  first_order        1 |    26
  upguide_start      0 |     0
  upguide_sheet      0 |     0
  upguide_done       0 |     0
  play_1m            1 |    26
  play_3m            1 |    23
  play_5m            1 |    19
  play_10m           1 |    18
  play_20m           1 |     2
  play_30m           1 |     2
  play_60m           1 |     1

== 나라별 사용자
  country | activeUsers
  그 외 | 70
  한국 | 8

== 재방문 (첫 접속 이후 N일째 활성 사용자)
  D0:81  D1:1  D2:1  D3:1  D4:1  D5:1

== 매출 · 결제 (원화, 광고는 AdMob 추정)
  activeUsers | totalPurchasers | firstTimePurchasers | purchaseRevenue | totalAdRevenue | totalRevenue
  78 | 4 | 4 | 15.288318 | 1.812214 | 17.100532

== 결제 상품별
  customEvent:product | eventCount | totalUsers
  starter_2900 | 2 | 2
  garden_pass_1m | 1 | 1

== 결제 깔때기 (상점 → 노출 → 시도 → 성공)
  eventName | eventCount | totalUsers
  offer_view | 398 | 6
  shop_open | 112 | 25
  starter_view | 72 | 23
  iap_begin | 5 | 4
  iap_cancel | 3 | 2
  iap_purchase | 3 | 3

== 묶음 노출 (어디서 · 무엇)
  customEvent:id | customEvent:from | eventCount | totalUsers
  energy_3900 | energy_dialog | 201 | 6
  piggy_5900 | shop | 72 | 6
  milestone_4900 | shop | 38 | 6
  milestone_4900 | popup | 36 | 6
  energy_3900 | shop | 33 | 5
  piggy_5900 | slot | 14 | 4
  milestone_4900 | ending | 4 | 3

== 로그인 성공 방식 (기기마다 첫 성공)
  method | country | totalUsers
  guest | 그 외 | 25
  google | 그 외 | 3
  google | 한국 | 1

== 로그인 실패 이유 (취소 포함)
  customEvent:via | customEvent:code | eventCount | totalUsers

== 튜토리얼 단계별 도달
  customEvent:step | totalUsers
  (not set) | 26
   | 3

== 광고 자리별 시청
  customEvent:kind | eventCount | totalUsers
  (not set) | 75 | 8
   | 16 | 1

== 월간 이벤트
  eventName | eventCount | totalUsers

== 이야기 · 저금통 · 묶음
  eventName | eventCount | totalUsers
  friend_letter | 27 | 7
  milestone_open | 10 | 6
  diary_page | 8 | 6
  piggy_full | 3 | 3
  piggy_ready | 3 | 3

== 막히는 순간
  eventName | eventCount | totalUsers
  energy_empty | 192 | 7
  orders_done | 19 | 4

== 사용자 레벨 분포 (마지막 상태)
  customUser:player_level | activeUsers
  (not set) | 64
   | 9
  1 | 28
  2 | 3
  3 | 2
  4 | 4
  5 | 3
  6 | 2
  7 | 2
  8 | 2
  9 | 3
  10 | 3
  11 | 2
  12 | 2
  13 | 2
  14 | 2
  15 | 3
  16 | 2
  17 | 1
  18 | 1
  19 | 1
  21 | 2
  22 | 2
  23 | 2
  24 | 1
  25 | 1
  26 | 1
  27 | 1
  28 | 1
  29 | 1
  30 | 1
  31 | 1
  32 | 1

== 결제자 · 패스 구분
  customUser:payer | customUser:pass | activeUsers
  (not set) | (not set) | 64
  no | none | 31
   |  | 9
  (not set) | none | 4
  yes | none | 4
  yes | timed | 4
  no | (not set) | 2
  no | sub | 1
  yes | (not set) | 1
```
