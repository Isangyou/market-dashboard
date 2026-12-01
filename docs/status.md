# 현재 상태 (장중 루프 항목은 2026-12-01 화요일 기준, 그 밖의 항목은 각 섹션 날짜 기준)

다음 세션에서 이어가기 위한 요약. 수치는 모두 실제 실행 결과.

## 링크
- 저장소: https://github.com/Isangyou/market-dashboard (public, main)
- 시장 모니터: https://isangyou.github.io/market-dashboard/
- 장중 모니터: https://isangyou.github.io/market-dashboard/intraday.html
- 기술적 지표: https://isangyou.github.io/market-dashboard/technical.html
- 미국 옵션: https://isangyou.github.io/market-dashboard/options.html

## 구성 요약
| 구분 | 파일 | 상태 |
|---|---|---|
| 일별 수집 | `fetch/run.py` (+naver/yf/fred/krx) | 동작 확인. 로컬 py3.9, Actions py3.11 |
| 장중 수집 | `fetch/intraday.py` | 휴장일 skip, `--force` 백필, 증분 페이지 수집 확인. **미국 선물 1분봉**(`us_futures`: NQ=F·CL=F, `fetch/yf.py us_future_1m`) — 3분 루프마다 yfinance 5일치 1분봉을 받아 KST 06:00(전일 미국장 마감, 17:00 ET 서머타임 기준) 이후만 저장, 같은 t는 덮어쓰기. 기준가 = 06:00 이하 마지막 1분봉 종가(정산가 아님). 실패 시 이전 값 + stale. 09-28 16:15 확인: 각 536봉, 약 10분 지연, NQ 30,613.5(기준 30,889.25, -0.89%) · CL 93.99(기준 92.41, +1.71%). `--force`로 지난 날을 채울 땐 받지 않음 |
| 휴장일 판정 | `fetch/market_day.py` | 네이버 market-status `today.isTradingDay`. 실패 시 평일=거래일 |
| 일별 배치 | `.github/workflows/update.yml` | 매시 정각 + 거래일 장중 :15/:30/:45. 푸시 후 pages.yml 호출 |
| 장중 배치 | `.github/workflows/intraday.yml` + `scripts/intraday_loop.sh` + `scripts/intraday_guard.sh` | **12-01 재설계** (아래 장애 이력). 트리거: GitHub cron 07:45 + 예비 08:00~15:30 15분마다(UTC 변환은 yml 주석). 스케줄 실행이 시작 창(07:45~20:00 KST) 밖에 뜨면 건너뜀. 07:45 시작 → 08:00까지 대기 → **3분 루프** → 오전(~12:10)·오후(~15:40)·저녁(~20:05, 10분 간격) 세 잡. 모든 잡 `checkout ref: main` + 루프가 매 회차 `origin/main`에 맞춘 뒤 수집. 죽은 루프 판정(스케줄): (a) 시작 20분 안에 첫 장중 커밋 없음 (b) 마지막 커밋 후 10분(15:45 이후 25분) → `gh run cancel`(60초 무응답이면 force-cancel) 후 새 루프. 07:45~08:05 시작 실행만 (a) 기준 08:00. 살아 있으면 건너뜀. 수동 `mode=loop` = 판정 없이 기존 실행 전부 취소 후 새 루프 / `once`·`once-force` = 취소 없이 1회. 워치독: 수집 1회 150초 초과 kill, 푸시 실패마다 rebase abort, 3회 연속 실패 → fetch+reset 후 재수집·푸시, 또 3회 실패 → exit 1 |
| 미국 옵션 | `fetch/options_live.py` + `scripts/options_loop.sh`·`options_guard.sh` + `.github/workflows/options.yml` + `options.html` | **2026-11-15 작성, Actions에서는 아직 실행 전**. 스냅샷은 main이 아니라 `options-data` 브랜치(커밋 1개) → pages.yml이 배포 때 합침. 상세는 아래 11-15 항목 |
| 배포 | `.github/workflows/pages.yml` | Actions 배포(deploy-pages). 사람 푸시=push 이벤트, 봇 푸시=워크플로가 `gh workflow run pages.yml` 호출 |
| 화면 | `index.html`(일별·쿨 라이트, 슬레이트 블루), `intraday.html`(장중·웜 라이트, 세이지 그린 — 09-29 다크에서 전환), `weekly.html`(쿨 라이트) | 상호 링크에 테마 표기(라이트(블루)/라이트(그린)). 장중 차트 색은 전부 CSS 변수(`C.*`)로만 지정 — 7개 차트 색 전수 확인 결과 팔레트 밖 색 없음. 일별에 VIX 독립 차트(3개월 기본·20일 이평·range slider, 보이는 구간에 y축 맞춤), 유가는 WTI·Brent만(유가 | VIX 한 줄). **차트 배치(10-06): 유가 | VIX → VKOSPI | ADR** (모바일 1열 같은 순서. `ADR_ENABLED = false`면 VKOSPI 한 줄 전체 폭). 상단 카드 7개 4+3(모바일 2열): 코스피 외인 · 코스닥 외인 · USD/KRW · VKOSPI / 미국채 10Y · WTI · VIX. DXY·국고 10Y 카드는 뺌(09-29) — DXY는 환율 스파크라인, 국고는 국고채 3Y·10Y 차트에 그대로. 메인 차트 아래 **삼성전자 | SK하이닉스**(각각 상하 2패널 x축 공유, 6개월 기본·range slider: 위 종가 + 50일 이평 점선, 아래 50일 이격도 + 100·105·95 연회색 점선(간격 좁으면 100 라벨만), 제목 옆 현재 이격도, 이평·이격도 자체 계산 표기, 범위 바꾸면 두 y축 모두 재조정). 09-23 기준 이격도 삼성전자 112.1 · SK하이닉스 109.9. **코스피·코스닥 이격도 차트는 비활성**(`index.html` `INDEX_GAP_ENABLED = true`로 켜면 그 아래 줄에 추가, 09-23 코스피 105.9 · 코스닥 105.2) — kospi/kosdaq.json 수집은 계속. **VKOSPI**(ADR 옆, 원값만 — ND 조항으로 이평선 없음, 아래 'KRED, CC BY-NC-ND 4.0'). 장중 페이지 카드 8개 4×2: 코스피 · 외국인 현물(코스피) · 외국인 현물(코스닥) · 외국인 선물 / USD/KRW · 60일 위치 · VKOSPI · 기준시각. 현물 카드는 시장별로 분리(09-29, 금액 큰 글씨 + 'HH:MM 기준 · 장중 누적 잠정', 섹션이 없으면 '수집 대기') — 코스닥 장중값(E25 `marketType=KOSDAQ`)은 원래부터 3분 루프에서 수집 중이라 수집 코드 변경 없음. VKOSPI 전일 종가 + 직전 60거래일 분위(장중값 아님). 장중 페이지 **자동 갱신**: 장중(08:50~15:50 KST) 60초·그 외 10분마다 `?t=` 붙여 오늘 파일을 다시 받아 내용이 바뀐 경우만 Plotly.react, '갱신 HH:MM:SS' 잠깐 강조, 탭 숨김 시 정지·복귀 시 즉시 1회, `uirevision`(거래일)으로 사용자 확대 유지. 장중 페이지 그리드 = 선물 투자자 | 프로그램 → **나스닥100 선물 | WTI 선물**(1분봉 선, x 06:00~15:45, 전일 마감 기준선·09:00 세로선 연회색 점선, 제목 옆 현재값·전일 마감 대비 %, '지연 시세 · 마지막 봉 HH:MM', 카드 추가 없음) → USD/KRW | 60일 위치. **거래대금 차트 비활성 — 20거래일 누적 후(약 10-20) 활성화**(`index.html` `TV_ENABLED = true`: 증시자금동향 위에 코스피 | 코스닥, 거래대금(조) 막대 슬레이트 블루 + 20일 평균 회색 점선, 6개월·range slider, 제목 옆 최근값·20일 평균 대비 배율, 20일 전엔 '누적 중 (n/20일)'). **증시자금동향 행**(유가 | VIX 아래, 3열 카드: 고객예탁금·신용잔고·주식형펀드 기본 + 혼합형·채권형 토글, 최신값·전주대비(7일 전 이하 마지막 값)·기준일·지연 거래일 수(투자자 일별 날짜로 셈), 1년(09-29에 3개월→1년), 1만억 이상 조, 신용잔고 90일 고점 대비). 빈 데이터·부분 누락 상태에서 에러 없음(데스크톱 1440/모바일 390) |
| 엔드포인트 | `docs/endpoints.md` | E1~E23 일별, E24~E28 장중, E29~E30 등락 종목 수, E31~E32 증시자금동향, E33 VKOSPI(KRED), E34 국내 지수 일별, E35 종목 일별, E36 지수 거래대금 |
| 지수 거래대금 | `naver.index_trading_value`(E36) → `data/series/tv_kospi.json`·`tv_kosdaq.json` (억원, source=naver:index_sise_time) | 네이버가 **최근 약 6거래일만** 보관 → 과거분 없음, 09-17부터 누적(09-29 현재 6일). update.yml 매 실행 kospi.json 최근 10거래일 중 빠진 날만 요청(보통 장 마감 후 시장당 1건). 6거래일 넘게 못 받은 날은 영구 결측 |
| 종목 일별(이격도용) | `naver.stock_daily`(**E35b**, 11-09 교체), 종목 목록 `naver.STOCKS` = 삼성전자 005930·SK하이닉스 000660 → `data/series/stock_{코드}.json` (source=naver:stock_daily_prices, KRX 정규장 종가, 원) | 첫 실행 4페이지(400행, 2025-03-20~), 이후 1페이지. 오늘 행은 15:40 이후만 |
| 코스피·코스닥 일별 | `naver.prices_history`(E34) → `data/series/kospi.json`·`kosdaq.json` (source=naver:index_price) | 첫 실행 5페이지(299행, 2025-07-07~), 이후 매 실행 1페이지. 오늘 행은 15:40 KST 이후만 저장(장중 실시간값 제외), asof=그날 15:30. latest.json items에도 들어가나 상단 카드는 추가 안 함 |
| VKOSPI | `fetch/kred.py`(E33) → `data/series/vkospi.json` (source=kred:KRVKOSPI, 2010-01-04~, 4,118행) | 요청 1회 = 전체 이력. update.yml 안에서 `kred_due`로 하루 ≤2회(16:30 이후 1회 + 당일값 없으면 20:00 이후 1회). 실패 시 카드 stale. 09-28은 로컬 확인 2회로 소진 → Actions 첫 요청은 09-29 16:30 이후 |
| 증시자금동향 | `fetch/naver.py deposit_trend`(E32) → `data/series/deposit.json` (고객예탁금·신용잔고·주식형/혼합형/채권형 펀드, 억원) | 2002-05-03~2026-09-22 6,006일 백필(로컬 1회). update.yml 매 실행 최신 1페이지, `asof`=기준일이라 값이 같으면 파일 안 씀(재실행 0건 변경 확인). 2거래일 지연. 파일 1.26MB(gzip 약 170KB) — 화면이 전체를 읽음 |
| ADR | 1차 `fetch/adrinfo.py`(E37) → `data/series/adr_kospi.json`·`adr_kosdaq.json` (source=adrinfo, 2019-10-07~, 1,718·1,717행). 폴백 `fetch/naver.py breadth`(E29) → `breadth_*.json` → `run.py adr_from_breadth` → `adr_naver_*.json` | **2026-10-06 adrinfo 이력 등록**: 사용자 제공 `adr_history_adrinfo.json`으로 시드(파일은 원본 그대로 보존). update-data가 평일 16:00 KST 이후 첫 실행에서 하루 1회 요청(`meta.adrinfo_fetches`), 새 날짜만 이어 붙임. 403이면 그날은 네이버 계산값을 넣고(화면 점선) 다음 날 adrinfo 값으로 교체. 네이버 계산값은 20거래일째(약 10-27)부터 생김 → 그전엔 폴백할 값이 없음. **일별 차트 활성**(VKOSPI \| ADR 행 — 10-06 배치 변경, 1년 기본·range slider·120·75 연회색 점선·adrinfo 실선/네이버 점선·출처 adrinfo.kr) |

## 장중 루프 장애 이력
| 날짜 | 증상 | 원인 | 조치 |
|---|---|---|---|
| 2026-09-28 (월) | ① 08:35 cron 실행 0건 → 09:06 수동 시작 ② 12:10~13:50 pm 잡 무응답, 커밋 0건. cancel 4분+ 무응답 → force-cancel, pm 로그 유실 | ① GitHub schedule 누락 ② 당시 미확정. 10-06·12-01과 같은 패턴(pm 잡 시작 직후부터 커밋 0)이라 아래 ③과 같은 원인으로 **추정**(로그 유실로 확인 불가) | 15분 예비 cron, 3분 루프, 수집 timeout 150초, 단계별 로그, 중복 판정(`intraday_guard.sh`, 10분 무활동 → cancel) |
| 2026-10-06 (화) | 12:09 이후 장중 커밋 없음 → 14:58 수동 재시작까지 **약 2시간 50분 공백**. 루프 자체는 돌았음(pm 56회 rc=1) | ③ pm 잡이 실행 생성 시점(08:24) 커밋으로 체크아웃 → 첫 푸시의 `pull --rebase`가 오늘 파일에서 add/add 충돌 → rebase 중단 상태로 방치 → 충돌 표시가 든 JSON을 매 회차 `JSONDecodeError`(rc=1). 12:18 예비 cron은 "마지막 활동 542s(<600s) → 살아 있음"으로 건너뜀, 이후 예비 cron 누락 | 당시엔 원인 미파악, 수동 재시작만 (12-01에 Actions 로그로 확인) |
| 2026-12-01 (화) | 03:58 스케줄 실행 #233이 08:00까지 4시간 대기. 수동 #234(07:59)·#235(08:02)는 "#233 살아 있음"으로 건너뜀. #233 am은 08:03~08:57 정상 푸시 후 **08:59 잡 한도(300분)로 종료**, pm은 08:59~10:56 푸시 0회 → 10:55 수동 #236이 취소. #236도 pm(12:12~15:42) 푸시 0회, ev(15:42~)도 같은 체크아웃 | GitHub cron 지연(03:58은 어느 cron 시각과도 안 맞음 — UTC 변환 재확인) + 구 판정이 '실행 시작·08:00'을 활동으로 쳐서 대기 중 실행을 살아 있다고 봄 + 위 ③ 그대로(#233 pm add/add, #236 pm content 충돌 → `JSONDecodeError`) | **근본 수정**: 모든 잡 `ref: main` + 매 회차 `origin/main` 동기화(충돌 원천 제거), 푸시 실패 시 rebase abort, 3회 실패 → fetch·reset 후 재수집, 또 실패 → exit 1. 판정 재설계(20분 첫 커밋·10분 무커밋, 07:45~08:05만 08:00 예외), 시작 창 밖 스케줄 무시, 수동 loop는 기존 실행 전부 취소, 예비 cron 08:00~15:30 15분마다, `github.event.schedule` 로그 |

검증(12-01): 가짜 gh로 판정 15개 경우(12-01 실제 시각표 포함: 07:59에 #233 죽음 판정·취소), 로컬 bare 저장소로 루프 6개 경우(구 스크립트로 add/add → JSONDecodeError 재현 / 새 스크립트는 오래된 체크아웃·중단된 rebase에서 복구 / 푸시 거부 3회 → reset 후 성공 / 계속 거부 → exit 1 / 수집 timeout → rc=124).
남은 위험: GitHub cron이 통째로 누락되면 죽은 루프를 끌 트리거가 없음(외부 스케줄러 보류 중). `once` 수동 실행은 기존 루프를 취소하지 않음.

## 2026-11-22 (일) 위클리 옵션 11/18 stale 원인·수정 — CBOE 403(Cloudflare 차단)
- 증상: 11-20 주 옵션 시장 섹션이 11/20(금) 종가가 아니라 `CBOE 11/18(수) 16:15 ET 종가 체인`
- 원인 1 (수집): **11/19분·11/20분 CBOE 체인 요청 전부 HTTP 403**. 응답은 Cloudflare 차단 페이지("Sorry, you have been blocked"), 429 아님. positioning 실행 5회(11/20 03:02 · 11/21 02:40·07:32 · 11/22 13:04·13:18 UTC) × 10종목 모두 403. 마지막 성공 = 11/19 03:15 UTC 실행(11/18 종가 체인). 11/22 로컬(KR IP)에서도 403 → GitHub IP만의 문제 아님. options.yml 루프는 이번 주 cron 지연으로 실행 0회(11/20 회차만 14종목 403) → 요청량이 원인은 아님. 같은 CBOE의 일별 P/C(`cdn.cboe.com/data/...daily_options`)는 계속 성공
- 원인 2 (종가 체인 판정): 해당 없음 — 체인을 아예 못 받아서 판정까지 가지 않음. 다만 점검 중 확인: dte 기준일이 체인 거래일이 아니라 실행 시각으로 추정한 거래일(`us_market_date`)이었음 → 체인 `last_trade_time` 날짜로 바꿈(만기일 종가 체인이면 그날 만기 제외, 다음 만기 기준). 가상 체인 테스트: 11/20 종가 체인 → 만기 11/23~ · 다음 만기 11/30 월말 / 11/19 종가 체인 → 다음 만기 11/20
- 원인 3 (stale 폴백): run.py가 옵션 섹션이 비면 '이번 주 기존 값'(= 11/19 실행분, 11/18 체인)을 그대로 유지. 라벨은 그 체인의 chain_label만 찍어서 실패 사실이 안 보였고, 다음 만기도 이미 지난 11/20(SPX 17.1% 소멸)이 남아 있었음
- 수정: `options.collect` 종목별 실패 사유(`errors`, 'HTTP 403 · Cloudflare 차단' 등), 403·429면 나머지 종목 요청 생략. run.py `options_fail`{chain_date·실패 거래일 목록·사유} 누적 → 라벨 `stale · 11/18(수) 16:15 ET 종가 체인 기준 · 11/19(목)·11/20(금) 수집 실패(HTTP 403 · Cloudflare 차단)` (결론 블록 제목·weekly 상단·옵션/감마 부제). stale 체인의 다음 만기가 이미 지났으면 비움(`expired_opex`, 카드 'stale 체인 — 만기 이미 지남'). `--chain-dir`: 브라우저로 저장한 CBOE JSON으로 계산
- 11-20 주 파일: options_fail을 위 로그로 보충 후 `--rebuild-conclusion`(다른 주차 변경 0건). **11/20 종가 체인 재수집은 못 함** — 자동 요청이 차단됨(이 세션에서 우회 시도는 하지 않음). 브라우저로 받으면: 10개 URL(`https://cdn.cboe.com/api/global/delayed_quotes/options/{_SPX,SPY,_NDX,QQQ,_RUT,IWM,_VIX,TLT,GLD,USO}.json`)을 한 폴더에 `{심볼}.json`으로 저장 → `.venv/bin/python -m positioning.run --only options --chain-dir <폴더>` (월요일 장 시작 전, KST 23:30 이전에 실행해야 11/20 주로 들어감)
- options.yml 루프도 403·429 중단(같은 날 추가): `fetch/options_live.py`가 403·429를 받으면 나머지 종목 요청 생략 → 이전 값 stale + index `blocked`·`errors` 기록 → 종료코드 4 → `options_loop.sh`가 그 index만 푸시하고 루프 종료. options.html 상단에 `stale · 스냅샷 생성 시각에 CBOE 수집 실패(HTTP 403 · Cloudflare 차단), 이전 값 표시`. 30분 예비 트리거가 다시 띄우면 회차당 1회만 요청. 검증: 모의 403(요청 1회·rc 4·3종목 stale), 500은 계속 요청(3회·rc 0), 임시 클론+로컬 bare 저장소에서 루프 1회 푸시 후 종료

## 2026-11-15 (일) 미국 옵션 페이지 (options.html) — 작성, Actions 실행 전
- 새 화면 `options.html`: 종목별 콜/풋 거래량·OI, 시장 요약, IV·스큐. 종목 14개(`data/options_watchlist.json`). 소스 = CBOE 지연 체인(주간 포지셔닝과 같은 엔드포인트)
- **CORS 차단 확인**(11-15 14:07 KST, Claude 데스크톱 내장 브라우저, origin `https://isangyou.github.io`): `cdn-api.cboe.com`·`cdn.cboe.com` 둘 다 콘솔에 "No 'Access-Control-Allow-Origin' header is present" → 브라우저 직접 조회 불가 → 스냅샷 방식으로 확정
- **실제 체인 대조**(11-13 금 종가 체인. 같은 브라우저에서 CBOE JSON을 직접 열어 화면 계산식을 실행, `data/positioning/options_daily.json` 2026-11-13 행과 비교. 합계는 dte≥1 기준으로 맞춤):

  | | 콜 거래량 | 풋 거래량 | P/C 거래량 | P/C OI | 25Δ 스큐 | ATM IV 30일 (저장값) |
  |---|---|---|---|---|---|---|
  | SPY | 1,688,356 | 1,927,440 | 1.142 | 1.849 | 5.99 | 14.98 (14.97) |
  | QQQ | 1,031,794 | 1,192,867 | 1.156 | 1.112 | 7.56 | 25.98 (25.98) |
  | IWM | 205,618 | 518,576 | 2.522 | 2.399 | 4.92 | 18.60 (18.61) |

  거래량·P/C·스큐는 저장값과 전부 일치, ATM IV 30일은 0.01 이내
- 14종목 전부 파싱됨. 원본 합계 36.5MB(SPY 5.63MB·12,620계약 ~ PLTR 1.02MB) → 스냅샷 3.43MB(79,920계약). 스냅샷으로 다시 읽어 계산한 지표 = 원본으로 계산한 지표(14/14 동일)
- 응답 관찰: `Cache-Control: max-age=0, s-maxage=5, stale-while-revalidate=5`. `timestamp`는 요청 시각이 아니라 CBOE가 파일을 만든 시각(Last-Modified와 2초 차) — 05:09 UTC 조회에 SPY 11-14 23:57:55, AAPL 11-14 23:15:32 등 3~7시간 전 값이었다. `iv30`·`iv30_change`·`price_change_percent`는 ETF 포함 14종목 모두 있음. 휴장 중 `iv30_change`는 14종목 전부 0 → 화면은 0이면 '–'
  - 따라서 주간 화면 chain_label의 "(수집 …KST)"도 실제 요청 시각이 아니라 CBOE 파일 생성 시각이다(표기 문제, 수치 영향 없음. 미수정)
- 심볼 루트에 숫자가 낀 계약(`B1SPY261120C00710000` 등)이 SPY 224·IWM 140·NVDA 214·TSLA 256건. 같은 만기·행사가의 정규 계약과 별개 상품군이고 거래량은 SPY 10계약(정규 3,615,796)·NVDA 133계약 → SYM_RE로 제외(positioning과 같은 처리)
- 저장 방식: 스냅샷은 main에 커밋하지 않음(`.gitignore` `data/options/`). `scripts/options_loop.sh`가 `options-data` 브랜치에 부모 없는 커밋 1개로 강제 푸시 → `pages.yml`이 배포 때 `git archive`로 합침
- 로컬 검증(가상 체인 + 로컬 bare 저장소, gh·네트워크는 스텁): 루프 1회·반복·휴장 종료·실패 종목 stale·이전 스냅샷 이어받기 — options-data 커밋 수 항상 1, main 무변경. guard 8개 시나리오. pages.yml 모으기 단계 → `_site/data/options` 15개 파일 → 화면 14/14 표시, 390px 가로 넘침 없음. actionlint·shellcheck 통과
- **미검증**: (1) Actions에서 options.yml 실제 실행(once·loop·예비 트리거·guard) (2) 정규장 중 CBOE 파일 갱신 주기 — 5분 회차마다 timestamp가 바뀌는지, 지연이 실제 15분인지 (3) 장중 `iv30_change` 값이 16:35 ET 회차(종가 체인)에도 남는지 (4) 10:15 ET 휴장 판정이 실제 휴장일에 맞게 도는지 (5) 스냅샷 3.4MB를 5분마다 배포할 때 pages 배포 소요 시간
- 주의: 5분 루프는 14종목 × 약 85회 = 하루 약 1,200회 요청(원본 기준 회차당 36.5MB). 주간 포지셔닝도 같은 엔드포인트를 쓰므로 CBOE가 차단하면 둘 다 멈춘다 → 403·429가 보이면 `options.yml`의 `INTERVAL`을 600~900으로 늘릴 것

## 2026-11-16 (월) 위클리 결론 P/C — 거래량 기준(CBOE Index·Total·Equity) 추가
- 문제: 11-13 주 결론이 P/C를 OI 기준(1.41→1.40)만 보고 '지난주와 비슷'. CBOE 거래량 Index P/C는 11/6 1.26(직전 252거래일 최고) → 11/13 0.96(-0.30, 1년 금→금 주간 하락폭 2위 — 1위는 05-29 -0.34)
- `cboe_pc.week_stats(db, fri)` → 주차 파일 `cboe_pc_week`(금 종가·전주 금·주평균·전주 평균·Δ·changed·1년 백분위·하락 순위·unwind). run.py 정규 실행과 `--rebuild-conclusion` 둘 다 채움
- 판정: 세 비율 각각 금 vs 전주 금, 주평균 vs 전주 평균 중 하나라도 |Δ| ≥ 0.10(2자리 반올림)이면 옵션 블록 '변화 없음' 해제. 결론 표기 `P/C(OI) 1.40 (지난주 1.41) · 거래량 Index P/C 0.96 (전주 금 1.26, -0.30, 1년 고점에서 하락)` + 세 비율 상세 줄. 쉽게 말하면에 '⚑ 헤지 피크 후 되감기'(전주 금 1년 상위 10% & 금→금 −0.20 이상), 종합에도 한 구절
- 11-13 주: Index 변화(-0.30, 되감기 플래그) · Total 변화(-0.10) · Equity 비슷(+0.04, 주평균 +0.02)
- `--rebuild-conclusion` 8개 주차: brief·markdown·cboe_pc_week 외 변경 0건. 옵션 블록 '변화 없음'이 바뀐 주 = 10-09(True→False, Index +0.27). 09-25는 전주 스냅샷 없어 None 유지
- 미검증: weekly.html 브라우저 렌더(이번 세션 권한 거부로 미실행 — 화면 코드는 변경 없음, brief 텍스트를 그대로 출력)

## 2026-11-09 (월) E35 종목 일별 404 → E35b 교체 · 엔드포인트 전수 점검
- 원인: `/domestic/detail/{code}/trend` 404 (저장값 마지막 10-20 → 이격도 차트 3주 멈춤). Playwright로 `/domestic/stock/005930/price` 캡처 → 새 일봉 `stockSecurity/items/v2/domestic/{code}/daily-prices/paged?size=100&index=n` (endpoints.md E35b)
- **종가 필드 주의**: 새 응답은 `regularMarketClosingPrice`(KRX 15:30)와 `closingPrice`(NXT 애프터마켓 포함, 20:00까지 변함) 둘. 09-14부터 값이 갈림. 구 E35 저장값 = closingPrice(186/186일 일치)였음 → 09-14 이후 통합 가격이 섞여 있었음. KRX 정규장 종가로 통일하고 시리즈 전체 교체(source `naver:stock_daily_prices`, 400행 2025-03-20~2026-11-09, 값 바뀐 날 삼성전자 20·SK하이닉스 22)
- 11-09 종가·50일 이격도: 삼성전자 189,900원 · **77.4** / SK하이닉스 1,136,000원 · **71.9** (화면 = pandas 계산 일치). 일별 화면 1440·390 콘솔 오류 0
- 전수 점검(코드가 부르는 네이버 엔드포인트 35개 각 1회, 17:0x): 구 E35만 404, 나머지 34개 200·데이터 있음(미국 쪽 최신 11-06, 증시자금 11-05 = 정상 지연). KRED 200. adrinfo는 하루 1회 제한이라 생략(오늘 16:23 run.py에서 1회 수집됨)
- 같은 run.py 실행에서 E34 KOSPI가 read timeout 1회(재시도 즉시 200, 60행) → 이번 커밋의 latest.json kospi는 stale, 다음 update-data에서 해소

## 2026-11-09 (월) 현물 투자자 KRX+NXT 통합 · 장중 08:00~20:05
- 확인(Playwright, 16:13): 투자자별 매매동향 화면에 **KRX ↔ NXT 토글**만 있고 통합 선택지 없음. `tradeType=NXT`로 E3(일별, 2025-03-04~ 412일)·E25(시간별, 08:00~)·E5 모두 동작. 통합 tradeType 8종 전부 400 → **KRX + NXT 직접 합산** (endpoints.md E25-NXT)
- 장중(`fetch/intraday.py`): `investor_nxt`(NXT 단독) + `investor_total`(시각별 직전 값끼리 합산, 09:00 전 KRX=0). KRX `investor`도 15:40 컷 해제 → 20:05까지(15:40 이후 KRX 시간외 포함). 지수·선물·프로그램·환율은 그대로 ~15:40. 수집 창 08:00~20:05
  - 최신 행이 생성 중이면 일부 코드만 옴(NXT KOSPI 16:24 외국인 0.0 → 재조회 +490.2억) → 코드 수가 모자란 행은 건너뜀
  - 11-09 16:24 KOSPI 외국인: KRX -6,753.1억 + NXT +490.2억 = **-6,262.9억**, 기관계(통합) +6,798.0억 / KOSDAQ 통합 -919.3억. 프리마켓 NXT 08:30 -236.8억 · 09:00 -691.6억
  - 1회 수집 약 26초(첫 수집, 증분 아님) — timeout 150초 안
- 배치(`intraday.yml`): cron 07:45 + 08:00~08:45 15분 예비 → **08:00 시작**, 오전(~12:10, timeout 300분)·오후(~15:40) 3분 + **저녁 잡 `ev`(15:40~20:05, `INTERVAL=600` 10분)**. guard 기준점 08:50 → 08:00. 저녁은 10분 간격이라 IDLE_MAX 600초에 걸릴 수 있으나 예비 cron이 15:35에 끝나 판정 안 받음
- 장중 화면: 외국인 현물 카드(코스피·코스닥) 큰 글씨 = 통합(태그 'KRX+NXT 통합 · 프리마켓 포함'), 아래 기관계(통합), 작은 글씨 KRX 단독 외국인·기관계. 메인 차트 투자자 선 = 통합, x축 07:55~(애프터마켓 행 있으면 마지막+10분, 최대 20:05), 08:00~09:00·15:30~20:00 연한 음영(그 구간에 NXT 행 있을 때만). 60일 위치 = **KRX 단독 유지**(15:40 이후엔 '시간외 일부 포함' 표기). 자동 갱신 1분 주기 구간 08:00~20:10
- 일별 화면: `run.py`가 `investor_nxt_{kospi,kosdaq}.json`(412행) 수집, latest.json `investor[m].nxt`. 외국인 카드 큰 글씨 KRX 그대로 + 작은 글씨 'KRX 최종치 (NXT 제외) · NXT 포함 합산 -6,312억 (NXT +488억 · 16:23 잠정)'. 당일 NXT asof는 20:00까지 시각 포함
- 렌더링 intraday·index 1440·390 콘솔 오류 0, 가로 넘침 없음
- 별건: E35 종목 일별 404 → 같은 날 E35b로 교체(위 섹션)
- 미검증: Actions 07:45 cron 실제 기동·08:00 첫 커밋, 저녁 잡 10분 루프 끝(20:05)까지, NXT 프리마켓 08:00~08:50 증분 수집 중 부분 행 빈도, 휴장일(KRX만 휴장·NXT도 휴장) 판정

## 2026-11-08 (일) 위클리 CBOE Put/Call Ratio 독립 차트
- 소스: `cdn.cboe.com/data/us/options/market_statistics/daily/{YYYY-MM-DD}_daily_options` (CBOE 일별 통계 화면이 읽는 JSON, `ratios` 배열) → `positioning/cboe_pc.py` → `data/positioning/cboe_pc.json`(16KB). positioning.run에서 options 섹션과 함께 갱신(실패해도 리포트 계속)
- 백필: 265평일 요청 → 255행(2025-11-03~2026-11-06), 403 10일 = 전부 미 증시 휴장일(추수감사절·성탄·신정·MLK·대통령의날·성금요일·메모리얼·준틴스·7/3·노동절). 재실행 요청 0
- 11/6 Index 1.26(20일 평균 대비 1.23배) · Total 0.95(1.07배) · Equity 0.59(0.97배) — pandas 독립 계산 일치(10-02 주 선택 시 0.86·0.78·0.58 / 0.89·0.94·1.05배도 일치)
- 화면: 1440·390 콘솔 오류 0, 가로 넘침 없음, 높이 400px, 기본 범위 2026-08-06~11-06, 확대 시 y 재조정, 호버 날짜·세 값
- 미검증: 다음 positioning 실행(Actions)에서 11/9~ 행이 붙는지, CBOE 당일 공표 시각(KST 07:10 회차에 전일분이 이미 있는지)

## 2026-11-08 (일) 위클리 옵션 체인 시각 표기·배치 시각
- 원인: 화면의 옵션 시각 = CBOE `timestamp` 원문(예: `2026-11-08 01:30:19`) — 실제로는 **UTC 수집 시각**(HTTP Last-Modified 01:30:22 GMT와 일치)이라 KST처럼 읽혔음
- 표기: `CBOE 11/6(금) 16:15 ET 종가 체인 (수집 11/8(일) 10:30 KST)` — 거래일 = `data.last_trade_time`(ET), 체인 시각 = 수집 − 15분, 그 거래일 16:15 ET 이후면 '종가 체인', 아니면 '장중 스냅샷'. 저장: 기초자산별 `chain_asof`, `asof.options_chain`·`options_label`. weekly.html 상단 메타·옵션 시장·딜러 감마 부제, brief 2번 블록 제목, 마크다운 '기준' 줄
- 판정 테스트 8건(일요일 수집→금 종가, 금 11:45 EST→11:30 장중, 16:25→16:10 장중, 16:35→종가, 월 개장 전→금 종가 등) 기대대로. 실제 CBOE 수집(scratch 폴더) SPX·SPY·NDX 모두 11/6 16:15 종가 체인
- 과거 7개 주차: `--rebuild-conclusion`이 저장된 timestamp로 채움(거래일 평일 추정) → 전부 금요일 종가 체인. asof·brief·markdown·chain_asof 외 변경 0건
- 확정 조건에 '종가 체인' 추가 — 금요일 정규장 중 수동 실행이면 '진행 중'으로 남고 다음 실행에서 확정
- 스케줄: 월~목분 KST 화~금 07:10(UTC 월~목 22:10) 그대로, **금요일분 KST 토 06:30**(UTC 금 21:30 = 17:30 EDT / 16:30 EST) + 예비 토 09:30. 참고: 실제 schedule 기동은 cron보다 3~5시간 늦음(10-27~11-07: 22:10 UTC 예정 → 00:35~03:27 UTC)
- 렌더링 1440·390 콘솔 오류 0, 가로 넘침 없음
- 미검증: 장중(정규장 중) 수집이 실제로 '장중 스냅샷'으로 찍히는지(자동 배치는 전부 장 마감 후), EST 기간 06:30 KST 회차는 마감+15분 직후라 CBOE CDN 캐시가 늦으면 장중으로 판정될 수 있음 → 그 경우 예비 회차가 확정

## 2026-10-18 (일) 위클리 결론 구조 — 데이터 성격 순
- `brief` 구조 교체: `line·changes·risk` → `blocks`[1 관측 포지션(COT) · 2 관측 시장 상태(옵션) · 3 추정(모델, 항목별 `assume`)] + `overall`("관측: …. 모델상으로는 ….") — 규칙은 docs/positioning.md
- weekly.html 섹션 재배치: 0 결론 → 1 COT(관측) → 2 옵션 시장(관측: IV30·스큐·P/C·최대 OI 행사가 카드·표·일별 추이) → 3 추정: 3-1 딜러 감마(카드·행사가별 GEX·프로파일·표·GEX/zero-gamma 일별 추이) · 3-2 CTA · 3-3 교차. 옵션 섹션의 GEX 항목은 3-1로 분리, 기초자산 선택도 따로
- 근거 수치(report.py) 같은 순서 + [관측]/[추정] 태그
- `--rebuild-conclusion` 4개 주차: conclusion·brief·markdown 외 변경 0건. 1440·390 × 4주차 콘솔 오류 0, 가로 넘침 없음
- 10-16 주 종합: "관측: COT(10/13)는 레버리지펀드 EUR 순숏 확대(-2.3σ) · 자산운용사 AUD 순숏 확대(-1.4σ) 외 5건 ≥1σ · SPX 옵션은 IV30 14.3%(+2.4%p)·스큐 +6.2vp(+2.8)·P/C 1.44(+0.01)로 옵션이 비싸지고 하락 대비 수요 증가 · … 모델상으로는 딜러 자동 매수 흐름 소멸 … 하방 안전판은 CTA 매도선(-3.0%) 1겹만 남음 · CTA 롱 65%(3년 49백분위)."

## 2026-10-18 (일) 위클리 감마 해설 수정
- 버그: 10-16 주 '다음 옵션 만기' = 10/16(이미 지난 날, 소멸 0%). 원인 `options.next_monthly_opex`가 기준일=셋째 금요일이면 그날을 고름 → `next_opex()`로 교체(기준일 이후 월말물·월물 중 가까운 것). 해설·근거 수치·weekly 카드는 0%·null·지난 만기면 문장 생략
- 10-16 주 파일 보정: CBOE 체인 재요청(주말, 타임스탬프·spot·GEX·zero-gamma 저장값과 일치한 9개 중 8개 — NDX는 타임스탬프 달라 미보정, 카드에서 0%라 생략됨) → SPX 다음 만기 **10/30 월말, |감마| 22.5%**
- 새 저장 필드: `gex_near_by_expiry`(35일 이내 만기별 GEX), `gex_profile.near_usd_bn`(35일 GEX 가격대별) — 다음 주 부호 전환 원인 분해용
- 10-16 주 감마 해설: 롱 +53.6 → 숏 -62.1$bn(합계 -115.7) = 지수 7,812→7,659(-1.9%) 효과 **-86.5**(복원됨) + 10/12·13·14·16 만기 소멸 **-42.5**(10-09 주는 상위 8개 만기만 있어 최소치, 10/15 누락) + 나머지 +13.3. zero-gamma 7,744(+1.1%)
- 종합: '딜러 자동 매수 흐름 소멸 … 하방 안전판은 CTA 매도선(-3.0%) 1겹만 남음'
- `--rebuild-conclusion` 4개 주차: brief·markdown 외 변경 0건(10-16은 위 옵션 필드 보정 포함). weekly.html 1440·390 콘솔 오류 0, 가로 넘침 없음

## 2026-10-11 (일) 위클리 결론 '쉽게 말하면' 해설
- `positioning/easy.py` 추가 → brief 각 항목 아래 해설 + 종합 한 줄(weekly.html·Notion 마크다운 하위 불릿). 규칙은 docs/positioning.md
- `--rebuild-conclusion`으로 3개 주차 재생성 — brief·markdown 외 필드 변경 0건. 10-09 주(COT 10-06): 감마 +12.6→+53.6$bn(4.3배), UB 레버리지펀드 숏커버 +82.6k(3.6σ), ES 20일 매도선 -2.6%(지난주 -1.5%), 쿠션 2겹
- 렌더링 1440·390 콘솔 오류 0, 가로 넘침 없음

## 2026-10-07 (수) 기술적 지표 페이지 (technical.html)
- 대상 4개: S&P500·나스닥 종합 = `fetch/yf.py index_daily` → `data/series/spx.json`·`ixic.json` (source=yfinance:^GSPC/^IXIC, asof = 그날 16:00 ET를 KST로). 첫 수집 1년(251행, 2025-10-07~2026-10-06), 이후 매 실행 1개월 재요청·병합. **미국장 마감(16:20 ET) 전엔 오늘 봉 제외** — 10-06 23:00 KST 가정 → 마지막 봉 10-05, 10-07 05:30 KST → 10-06 확인. 코스피·코스닥 = 기존 `kospi.json`·`kosdaq.json`(305행) 재사용
- 갱신: update-data(run.py)에 포함 — 매 실행 yfinance 2건 추가. Pages 배포 목록(`pages.yml`)에 technical.html 추가
- 화면: 2×2(S&P500 | 나스닥 종합 / 코스피 | 코스닥), 지수별 3단(종가+50일 이평 / 50일 이격도 110·90 / RSI 20 Wilder 70·30 — 10-07 가로선 정리: 이격도·RSI 패널은 이 두 줄씩만 연한 회색 점선, 100·105·95·50·격자선 제거, 네 지수 동일), 6개월 기본·range slider·드래그 시 세 y축 재조정. 카드 4개(기준일·장 마감 구분 태그)
- 지표 검증: 화면 값 = pandas 독립 계산 12/12 일치. 10-06 기준 이격도·RSI(20): S&P500 101.9·59.5 / 나스닥 104.5·63.7 / 코스피 103.6·51.3 / 코스닥 112.9·64.8
- 렌더링: 1440(2열)·390(1열) 콘솔 오류 0, 가로 넘침 없음. 세 기존 페이지 상단 링크에 "기술적 · 라이트(블루)" 추가(390 넘침 없음)
- 미검증: Actions 첫 실행에서 spx/ixic가 1개월 병합으로 갱신되는지, yfinance 일시 실패 시엔 파일 그대로(카드 기준일이 늦어짐, stale 표시는 없음)

## 2026-10-06 (화) ADR — adrinfo.kr 소스 등록
- 이력: `data/series/adr_history_adrinfo.json`(사용자 제공, source=adrinfo) → `adr_kospi.json` 1,718행 · `adr_kosdaq.json` 1,717행(2019-10-07~2026-10-06), asof = 그날 15:30 KST. 10-06 코스피 **84.31** · 코스닥 **101.76**
- 파서 검증: 16:07:42 `requests` 1회(일반 브라우저 UA) → 200, 98KB. 파싱 결과가 사용자 파일과 날짜·값 **차이 0건**. 이 요청을 `latest.json meta.adrinfo_fetches`에 기록 → 오늘 Actions는 다시 요청하지 않음
- 기존 네이버 계산값 파일 `adr_kospi/kosdaq.json`(빈 파일) → **`adr_naver_kospi/kosdaq.json`으로 이름 변경**. `adr_*.json`은 이제 화면용(adrinfo + 폴백)
- **오차 대조: 겹치는 날짜 0일 → 판단 불가, 집계 기준 변경 안 함.** 네이버 등락 종목 수는 09-28~10-06 **6거래일**만 있고 ADR은 20거래일 합이라 첫 계산값이 약 10-27. 등락 종목 수 일별값으로 adrinfo ADR을 역산하는 것도 불가(20일 창 앞쪽 값 미지)
  - 참고(일별 원값, 대조 아님): 10-06 네이버 KOSPI 상승 425 · 하락 461 · 보합 32(합 918) / KOSDAQ 1,012 · 645 · 81(합 1,738). KOSPI 합 918은 ETF(수백 종목)를 포함한 수치보다 작음 → ETF 제외로 추정(미확인). 우선주·보합 처리는 미확인
  - adrinfo 산식(보합 제외 여부 등)은 받은 HTML에서 설명 못 찾음
- 폴백 시뮬레이션(임시 폴더, 가짜 등락 수 25일 + adrinfo None, 시각 10-07 17:00): 10-07 행이 `naver:indicators_breadth`로 채워짐, adrinfo 호출 1회, `adrinfo_due` 15:59 False · 16:00 True · 같은 날 2번째 False · 토요일 False
- 화면: 데스크톱 1440·모바일 390 콘솔 오류 0, 가로 넘침 없음. 1년 기본 범위 2025-10-06~2026-10-08

### 10-07 이후 확인할 점
1. 10-07 16:00 이후 첫 update-data 실행: `adrinfo 요청: 성공`, `adr_*.json`에 10-07 1행씩 추가, `meta.adrinfo_fetches` 1건. 403이면 로그 `adrinfo → HTTP 403`
2. adrinfo **당일 값 확정 시각 미검증**: 10-06 값(16:07 수집)이 다음 날 배열에서 바뀌면 경고 로그 `기존 날짜 값 변경 N건 (덮지 않음)` → 나오면 요청 시각을 늦추거나 직전 1일 덮어쓰기 검토
3. GitHub 매시 cron 누락이 잦음(09-28 기록) → 16시대 실행이 빠지면 그날 첫 실행(17·18시…)에서 요청. 하루 종일 안 돌면 다음 날 실행이 빠진 날까지 함께 이어 붙임
4. 공휴일(평일)엔 1회 헛요청(새 날짜 없음) — 하루 1회 범위 안

## 2026-10-06 (화) 외국인 상위 10 금액 0.0억
- 원인: 네이버 E5 응답 자체가 0. 필드명(`accTradeAmount`)은 그대로이고 `estimated=true`(장중 잠정)인 동안 전 항목 `"0"`, 순위는 수량순. 확정치(`estimated=false`)는 대략 20~23시 KST에 나옴 — 상세는 endpoints.md E5
- 특정 시간대가 아니라 **거래일 내내**(첫 잠정 응답 ~10시부터 확정 전까지) 0. 09-28 이후 매 거래일 낮~저녁 화면에 0.0억 표시됐음
- 처리: 금액 전부 0 → 이전 유효값 유지 + stale(화면 표 "stale · 이전 값 (장중 잠정 · 금액 0)"). latest.json에는 이미 오늘 0값이 들어가 있어서 10-06 08:40 커밋(ef518c4)의 10-02 확정치를 1회 복원. 16:31 실행: KOSPI 매수1 삼성전기 1,976.1억 / 매도1 SK하이닉스 -2,118.7억, KOSDAQ 심텍 305.5억 / 리노공업 -590.6억 (10-02, stale)
- 재확인(16:40): 네이버 화면도 1일 탭 순매수 금액 "-"(외국계 추정합 기준 안내) → 우리 변환 문제 아님. 1주 탭 확정치로 키·단위 대조: 우리금융지주 5,996.2억 = 화면 599,616백만 (endpoints.md E5)
- 확정치 반영 확인(10-07): 10-06 16:30~20:44 사이 확정치 도착 → 20:44 update-data 실행에서 stale 해제, 10-06 값(코스피 매수1 삼성전기 1,615.6억). 네이버 1일 탭 화면과 40/40 일치 (endpoints.md E5)

## 소스 상태
| 소스 | 상태 |
|---|---|
| 네이버 | 1차. 로컬·Actions(미국 IP) 모두 403/429 없음 |
| yfinance | 폴백 동작. 단 `CNH=X` 이력이 1행뿐 → usdcnh는 매 실행 누적 중(전일대비는 2일치 쌓인 뒤) |
| adrinfo.kr | ADR 1차. 10-06 16:07 로컬 200. 09-28 장중 Playwright는 403(장중 크롤링 차단 문구) → 16:00 이후 하루 1회만 |
| FRED | `FRED_API_KEY` 없음 → 꺼짐. 키 없는 fredgraph.csv는 봇 차단 |
| pykrx | 기본 비활성(`run.py DEFAULT_DISABLED`). Actions의 새 pykrx가 `KRX_ID/KRX_PW` 환경변수 로그인 요구 메시지를 냄 → Secrets로 되살릴 수 있을지 미검증 |

## 알려진 값 차이 (의도된 것)
### 외국인 현물 순매수: 장중 페이지 vs 일별 페이지
09-23 KOSPI 외국인(9000+9001):

| 시각 | E25 `trend/time` 누적 | 반영 세션 |
|---|---|---|
| 15:30 | -6,844.0억 | 정규장 |
| 15:33 | -5,101.4억 | 장 마감 동시호가(종가 단일가) |
| **15:40** | **-5,101.5억** | ← 장중 페이지 저장 기준(`KEEP_UNTIL`) |
| 16:00 | -5,107.1억 | 시간외 종가 |
| 16:10 | -5,100.8억 | (이전 저장 기준이었음) |
| 18:00 | -4,858.1억 | 시간외 단일가 종료 |
| 20:04 | **-4,942.2억** | 18시 이후 변동 원인 미확인. = E3 일별값 |

- 일별 페이지: E3 `trend/daily`(tradeType=KRX) = **KRX 일별 최종치(정규장+시간외, NXT 제외)** = -4,942.19억
- 장중 페이지: E25 `trend/time`(tradeType=KRX) **~15:40 잠정치(시간외·NXT 제외)** = -5,101.5억
- NXT는 `tradeType=NXT`로 별도(09-23 +568.9억). 두 페이지 모두 미포함. (`tradeType=ALL/UNIFIED`는 500)
- 화면 표기: index.html 카드·메인 차트 부제 "KRX 일별 최종치…", intraday.html 카드 "장중 잠정" 태그+기준 문구, 60일 위치에 "기준 다름" 명시

### 기타
- 미국채 10Y: 카드(E6 현재값 5.165) vs 차트(E9 일별 종가 5.181) — 스냅샷 시각 차
- USD/KRW: naver = 하나은행 고시(1,359.0), yfinance 폴백 = 시장가(1,354.4). 폴백 구간은 점선, 카드 태그 변경

## 2026-09-28 (월, 첫 거래일) 상태

### 장중 배치
| 시각(KST) | 일 |
|---|---|
| 08:35 | GitHub cron으로 생성된 intraday 실행 **0건**. cron·UTC 변환·요일·휴장일 판정(`trading: true`) 모두 정상 → GitHub schedule 누락. update-data도 09-26 19:53Z 이후 매시 기대 ~48회 중 6회(29~46분 지연), 이날 08:00~09:00 회차 없음 |
| 09:06 | 수동 `mode=loop`(run 36360908144) → 09:06·09:10·09:15… 5분 간격 정상 |
| 09:19 | 15분 예비 cron 추가·루프 3분 전환 푸시. 이후 09:20·09:35·09:50 예비 회차도 0건 → 외부 스케줄러로 전환 결정 |
| 09:44 | `workflow_dispatch` API(외부 스케줄러가 보낼 요청과 동일) → 204, 중복 판정으로 skip 확인 |
| 12:10~13:50 | **장애**: pm 잡이 루프 단계에서 무응답, 커밋 0건(13:30 수동 once 1회만). cancel 4분+ 무응답 → force-cancel, pm 로그 유실. 원인 미확정(추적 보류) |
| 13:50 | `mode=loop` 재시작(run 36379276217) → 3분 간격 푸시 확인(13:50·13:51·13:54 … 14:36) |
| 14:37 | 새 중복 판정(`scripts/intraday_guard.sh`) Actions 실확인: "마지막 활동 69s 전 → 살아 있음, 건너뜀" |

오늘 반영된 장중 변경 (다음 실행부터 적용 — 지금 도는 pm 잡은 13:50 체크아웃본):
- 루프 5분 → **3분**(수집·커밋·푸시), 15:40 회차 보장. 1회 수집 약 13~15초(요청 간격 1.1초 유지)
- 수집 1회 `timeout 150`(rc=124 경고 후 다음 회차) + 단계별 로그(`[HH:MM:SS] #n fetch 끝 rc=… Ns`, `commit`, `push 성공 (시도 i, Ns)`, `대기 Ns → HH:MM:SS`)
- 중복 판정: 먼저 시작된 실행의 마지막 활동 = max(마지막 장중 커밋, 그 실행 시작, 08:50) 이 **600초 이상**이면 cancel → 60초 무응답이면 force-cancel → 새 실행 진행. 살아 있으면 skip. 조회 실패 시 진행. 가짜 gh로 5개 경우 검증(없음/08:50 대기 중/활동 3분 전/25분 무활동→cancel/무응답→force-cancel). **죽은 실행 취소 경로는 실환경 미확인**
- 시작 트리거: **장중 루프 시작은 당분간 수동(Actions → intraday → Run workflow, mode=loop), 외부 스케줄러는 추후**. GitHub cron(보조, 08:35~15:35 15분마다)은 유지

### 외부 스케줄러 (cron-job.org) 등록값 — **보류(추후 등록)**, 토큰은 사용자가 직접 입력
- 토큰: fine-grained PAT, 저장소 `Isangyou/market-dashboard`만, Repository permissions → **Actions: Read and write** (Metadata read-only 자동)
- 3건: 월~금 **08:35 / 08:50 / 09:05**, 시간대 **Asia/Seoul**
- `POST https://api.github.com/repos/Isangyou/market-dashboard/actions/workflows/intraday.yml/dispatches`
- 헤더: `Accept: application/vnd.github+json`, `Authorization: Bearer <토큰>`, `X-GitHub-Api-Version: 2022-11-28`, `Content-Type: application/json`
- 본문: `{"ref":"main","inputs":{"mode":"loop"}}` → 성공 **204**. 휴장일엔 calendar 잡이 skip
- (선택) update-data 마감 후 보장: 같은 토큰으로 `…/workflows/update.yml/dispatches` 본문 `{"ref":"main"}`, 월~금 15:50·18:05

### 그 밖의 오늘 변경
- ADR: 네이버 등락 종목 수 장 마감 후 누적 시작(과거분 없음 — adrinfo.kr 403 2회), 일별 차트는 비활성(`ADR_ENABLED=false`)
- 증시자금동향 행(2002-05-03~ 6,006일), VKOSPI(KRED, 2010-01-04~ 4,118행, 원값만), 상단 카드 9개

## 09-29 (화) 확인할 점
0. **미국 선물 1분봉**: 3분 루프에서 yfinance 호출(회당 2건) 소요·실패율(단계별 로그 `fetch 끝 … Ns`), 09-28 파일에는 없음(루프 종료 후 추가) → 09-29부터 쌓임. 월요일 외 평일은 기준 봉이 당일 06:00 KST 직전인지
1. **루프 시작(수동)**: 장중 루프 시작은 당분간 수동(Actions → intraday → Run workflow, mode=loop), 외부 스케줄러는 추후. 08:50 전에 실행해도 됨(08:50까지 대기 후 시작). GitHub 보조 cron이 먼저 떴으면 수동 실행은 calendar 로그 `[guard] … 살아 있음, 건너뜀`으로 끝나는 게 정상
2. **08:50 전 시작한 실행의 대기**: 이후 뜬 트리거(보조 cron·수동)가 대기 중인 실행을 죽이지 않는지(guard 로그 "마지막 활동 Ns 전"이 600 미만)
3. **3분 루프 전체**: 오전 약 68회·오후 약 72회, 마지막 15:40:05, 로그 끝 줄 `루프 종료 … 실행 N회 · 푸시 M회`. 단계별 로그로 fetch·push 소요 분포, `rc=124`(timeout) 발생 여부
4. **멈춤 재발 시**: (12-01 재설계 — 위 "장중 루프 장애 이력") 커밋이 10분 넘게 없으면 수동 mode=loop 실행 = 기존 실행 전부 취소 후 새 루프
5. **update-data**: 마감 후 1회라도 돌아서 `breadth_*.json`에 09-28·09-29 행이 생기는지, KRED 첫 자동 요청(16:30 이후, `meta.kred_fetches` 1건)으로 vkospi.json에 09-24 이후 값이 붙는지(KRED 당일 반영 시각 미확인)
6. **Pages 배포**: 3분 루프로 시간당 최대 20회 dispatch — pages concurrency로 중간 건 취소·배포 지연
7. **장 시작 전(08:50~09:00)**: 전일 데이터가 대상일 필터로 버려지는지
8. update.yml 장중 투자자 잠정치 → 장 마감 후 E3 확정치로 덮이는지
9. 휴장일 게이트(2026-10-05 추정)에서 외부 트리거·예비 cron이 모두 calendar에서 끝나는지

## 열린 이슈 / 다음 할 일 후보
- **거래대금 차트 비활성 (09-29)**: `tv_*.json`이 20행 이상(약 10-20)이면 `index.html` `TV_ENABLED = true`. 6개월 차트가 채워지는 건 약 2027-03
- 증시자금동향: `totalElements` 6,007 vs 저장 6,006(날짜 중복 1건 추정, 미확인). 카드 차트는 3개월 고정(줌·range slider 없음)
- **ADR 네이버 계산값 ↔ adrinfo 대조 (미완)**: 겹치는 날짜 0일 — 위 10-06 항목. 약 10-27 첫 네이버 ADR이 나오면 `python -m fetch.run` 요약 줄 `adr KOSPI … 네이버 계산값과 겹침 N일 평균차 … 최대|차| …`로 확인 → 차이가 크면 집계 기준(ETF·우선주·보합) 조정
- **ADR 누락일**: 마감 후 update-data가 한 번도 안 돈 날은 breadth가 빠지고, ADR 창이 20거래일보다 길어짐(미보정)
- **VKOSPI 해결 (2026-09-28)**: 네이버·KRX 대신 KRED(kred.dev) 재공표 계열 사용(E33). 이전 보류 사유: 네이버 미제공(VKOSPI 코드 빈 배열·409), KRX는 로그인·인증키 필요 (상세는 git 이력의 이 파일 09-27판)
  - 라이선스 CC BY-NC-ND 4.0: 출처 표기함(일별 차트 아래·장중 카드). ND 조항 때문에 일별 차트의 20일 이평선은 제거(09-28), **원값만** 표시. 장중 카드의 60일 분위(파생 수치)는 남아 있음. 공개 저장소에 전체 이력(vkospi.json)을 원형 그대로 재배포 중
- **선물 최종치 누락**: 선물 정규장 15:45 마감. 09-23 외국인 선물 15:40 = +152계약 vs 16:06 최종 = +1,356계약. 수집 창(08:50~15:40) 밖이라 장중 페이지 선물값은 마감 전 잠정. 창을 15:50 이상으로 늘리거나 마감 후 1회 추가 수집 검토
- update-data schedule 누락 대응 후보: 장중엔 intraday 루프가 15분마다 `gh workflow run update-data` 호출 (미적용)
- 장중 파일 크기 약 190KB/일(indent=1) → 연 50MB 수준. 3분 루프로 스냅샷은 늘지만 이력(1분 행)이 대부분이라 크기 변화 작을 것(미확인). 필요 시 indent 제거·gzip·오래된 날짜 정리
- FRED 키 등록(`gh secret set FRED_API_KEY`) 시 미국채 폴백 11개 만기
- pykrx `KRX_ID/KRX_PW` Secrets 검토
- 메인 차트는 CLAUDE.md 사양대로 우축 USD/KRW(이중축) 유지 중

## 자주 쓰는 명령
```bash
cd ~/Documents/dash
.venv/bin/python -m fetch.run                     # 일별 수집 (로컬)
.venv/bin/python -m fetch.intraday --force --data-dir /tmp/x   # 장중 백필 테스트(저장소 밖)
.venv/bin/python -m fetch.market_day              # 거래일 판정
.venv/bin/python -m http.server 8000              # 로컬 확인 http://localhost:8000

export PATH="$HOME/.local/bin:$PATH"              # gh 위치
gh workflow run intraday -R Isangyou/market-dashboard -f mode=once        # 조건 적용 1회
gh workflow run intraday -R Isangyou/market-dashboard -f mode=once-force  # 최근 거래일 백필 1회
gh workflow run options -R Isangyou/market-dashboard -f mode=once          # 미국 옵션 스냅샷 1회(시각 무관) → options-data 브랜치 → pages
.venv/bin/python -m fetch.options_live            # 로컬 스냅샷 → data/options/ (.gitignore) → http://localhost:8000/options.html
gh run list -R Isangyou/market-dashboard -L 10

# 전역 credential.helper 미설정(의도). 로컬 푸시는 명령 단위로 gh 인증 사용:
git -c credential.helper= -c "credential.helper=!$HOME/.local/bin/gh auth git-credential" push
```
