# 주간 지표 2026-12-03

```
GA property 565225845, last 7 days
data streams: [('ANDROID_APP_DATA_STREAM', 'io.github.graviton94.mintandfriends', 'io.github.graviton94.mintandfriends')]
realtime (30 min): [('screen_view', '1'), ('session_start', '1')]

== 날짜별 사용자
  date | activeUsers | newUsers | sessions | averageSessionDuration
  20261126 | 21 | 12 | 36 | 14426.92428075
  20261127 | 33 | 18 | 46 | 6597.2500041739131
  20261128 | 32 | 13 | 46 | 447.01611265217394
  20261129 | 25 | 7 | 45 | 4867.4473171555555
  20261130 | 26 | 3 | 51 | 406.41620060784317
  20261201 | 20 | 4 | 25 | 817.16008136
  20261202 | 15 | 0 | 27 | 179.78296655555556
  20261203 | 8 | 0 | 13 | 79.312929461538459

== 앱 버전별 사용자
  appVersion | activeUsers
  1.0.25 | 22
  1.0.16 | 16
  1.0.0 | 15
  1.0.24 | 14
  1.0.22 | 13
  1.0.26 | 11
  1.0.17 | 7
  1.0.21 | 5
  1.0.15 | 4
  1.0.19 | 4
  1.0.20 | 4
  1.0.9 | 4
  1.0.23 | 3
  1.0.12 | 2
  1.0.18 | 2
  1.0.10 | 1
  1.0.13 | 1

== 이벤트 (많은 순)
  eventName | eventCount | totalUsers
  screen_view | 643 | 77
  user_engagement | 579 | 46
  ad_impression | 287 | 2
  session_start | 275 | 77
  offer_view | 162 | 2
  update_check | 159 | 24
  ad_reward | 140 | 5
  energy_empty | 133 | 2
  menu_tap | 125 | 3
  shop_open | 118 | 13
  starter_view | 74 | 12
  first_open | 57 | 57
  tutorial_step | 54 | 15
  order_milestone | 28 | 2
  upgrade_buy | 24 | 2
  market_buy | 23 | 2
  funnel_login_view | 21 | 21
  funnel_login_tap | 20 | 20
  level_up | 20 | 2
  tutorial_begin | 20 | 14
  discover | 19 | 4
  landmark_up | 17 | 2
  orders_done | 17 | 2
  daily_snapshot | 16 | 7
  funnel_home_view | 16 | 16
  update_start | 15 | 4
  funnel_first_spawn | 14 | 14
  funnel_login_ok | 14 | 14
  update_downloaded | 13 | 3
  app_remove | 12 | 12
  quota_ad | 12 | 1
  update_restart | 12 | 3
  friend_letter | 11 | 2
  app_update | 10 | 6
  friend_episode | 9 | 2
  decor_place | 8 | 2
  tutorial_complete | 8 | 4
  upgrade_max | 8 | 1
  friend_joined | 7 | 2
  landmark | 6 | 2
  share_open | 6 | 2
  ad_unavailable | 5 | 1
  gems_spend | 5 | 2
  spend_virtual_currency | 5 | 2
  update_store | 5 | 2
  area_complete | 4 | 2
  funnel_first_merge | 4 | 4
  issue | 4 | 3
  login_fail | 4 | 1
  ad_click | 3 | 2
  funnel_first_order | 3 | 3
  app_store_subscription_renew | 2 | 1
  milestone_open | 2 | 2
  share_done | 2 | 1
  app_exception | 1 | 1
  diary_page | 1 | 1
  iap_begin | 1 | 1
  iap_purchase | 1 | 1
  update_later | 1 | 1
   | 0 | 1

== 튜토리얼 · 첫 진행 깔때기
  eventName | totalUsers
  first_open | 57
  tutorial_step | 15
  tutorial_begin | 14
  tutorial_complete | 4
  area_complete | 2
  level_up | 2
  orders_done | 2

== 나라별 사용자
  country | activeUsers
  (not set) | 24
  United States | 24
  Germany | 6
  South Korea | 5
  India | 4
  Brazil | 2
  Philippines | 2
  Austria | 1
  China | 1
  Denmark | 1
  Italy | 1
  Japan | 1
  Laos | 1
  Moldova | 1
  Netherlands | 1

== 재방문 (첫 접속 이후 N일째 활성 사용자)
  D0:92  D1:11  D2:9  D3:8  D4:9  D5:6  D6:3  D7:3

== 매출 · 결제 (원화, 광고는 AdMob 추정)
  activeUsers | totalPurchasers | firstTimePurchasers | purchaseRevenue | totalAdRevenue | totalRevenue
  76 | 0 | 0 | 8.785314 | 3.0270019999999995 | 11.812316

== 결제 상품별
  customEvent:product | eventCount | totalUsers
  garden_pass_1m | 1 | 1

== 결제 깔때기 (상점 → 노출 → 시도 → 성공)
  eventName | eventCount | totalUsers
  offer_view | 162 | 2
  shop_open | 118 | 13
  starter_view | 74 | 12
  iap_begin | 1 | 1
  iap_purchase | 1 | 1

== 묶음 노출 (어디서 · 무엇)
  customEvent:id | customEvent:from | eventCount | totalUsers
  energy_3900 | energy_dialog | 73 | 2
  piggy_5900 | shop | 40 | 2
  energy_3900 | shop | 32 | 2
  milestone_4900 | shop | 16 | 2
  milestone_4900 | popup | 1 | 1

== 로그인 실패 이유 (취소 포함)
  customEvent:via | customEvent:code | eventCount | totalUsers
  google | cancelled | 3 | 1
  kakao | failed | 1 | 1

== 튜토리얼 단계별 도달
  customEvent:step | totalUsers
  (not set) | 15

== 광고 자리별 시청
  customEvent:kind | eventCount | totalUsers
  (not set) | 136 | 5
   | 4 | 1

== 월간 이벤트
  eventName | eventCount | totalUsers

== 이야기 · 저금통 · 묶음
  eventName | eventCount | totalUsers
  friend_letter | 11 | 2
  milestone_open | 2 | 2
  diary_page | 1 | 1

== 막히는 순간
  eventName | eventCount | totalUsers
  energy_empty | 133 | 2
  orders_done | 17 | 2
  ad_unavailable | 5 | 1

== 사용자 레벨 분포 (마지막 상태)
  customUser:player_level | activeUsers
  (not set) | 76
   | 7
  1 | 5
  11 | 1
  12 | 1
  13 | 1
  14 | 1
  16 | 1
  17 | 1
  18 | 1
  19 | 1
  20 | 1

== 결제자 · 패스 구분
  customUser:payer | customUser:pass | activeUsers
  (not set) | (not set) | 76
   |  | 7
  no | none | 6
  yes | none | 1
```
