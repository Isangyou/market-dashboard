# 시장 모니터 대시보드 (market-dashboard)

## 목적
외국인 수급·금리·환율·유가를 한 화면에 모아 보는 개인 리서치 대시보드.
정적 사이트(GitHub Pages) + GitHub Actions 15분 배치로 운영한다. 서버 없음.

## 폴더 구조
프로젝트 루트 = 이 CLAUDE.md가 있는 폴더(dash). 하위 프로젝트 폴더 없음.
```
./
  CLAUDE.md
  .venv/            # 로컬 가상환경 (playwright, requests, pandas). 커밋 제외
  fetch/
    common.py       # KST 시각·로거·@safe(실패 시 None) 공통 유틸
    naver.py        # stock.naver.com 비공식 JSON API 수집
    yf.py           # yfinance 폴백 (금리·환율·유가·VIX)
    krx.py          # pykrx 폴백 (투자자별 확정치)
    fred.py         # FRED 확정치 (미 국채)
    adrinfo.py      # adrinfo.kr ADR 이력 (HTML 내 배열 정규식, 하루 1회·16:00 이후)
    run.py          # 전체 수집 → data/*.json 갱신 (진입점)
    intraday.py     # 장중 수집 → data/intraday/YYYY-MM-DD.json (평일 08:00~20:05, 현물 투자자 KRX·NXT·통합)
    market_day.py   # 거래일(휴장일) 판정 — update.yml·intraday.yml 공용
    options_live.py # 미국 옵션 스냅샷 (CBOE 지연 체인 → data/options/, main에 커밋하지 않음)
  positioning/      # 주간 포지셔닝 리포트 (CTA 모델·CBOE 옵션·CFTC COT) — docs/positioning.md
    cta.py · options.py · cboe_pc.py(CBOE 일별 P/C) · cot.py · report.py(근거 수치) · brief.py(결론) · easy.py(쉽게 말하면) · run.py(진입점)
  data/
    latest.json     # 현재값 카드용 (값·전일대비·소스·기준시각)
    series/*.json   # 항목별 시계열 (날짜, 값, 소스)
    intraday/       # 장중 파일(날짜별) + index.json(날짜 목록)
    positioning/    # weeks/YYYY-MM-DD.json(주간, 금요일 키) + options_daily.json + cboe_pc.json(CBOE 일별 P/C) + index.json
    options_watchlist.json  # 옵션 페이지 종목 목록 (여기만 고치면 다음 회차부터 반영)
    macro/          # 매크로 지표 페이지용 CSV 10개 + meta.json (수동 갱신, 자동 수집 미연결)
    options/        # 옵션 스냅샷 {SYM}.json + index.json — .gitignore. options-data 브랜치에만 있고 배포 때 합쳐짐
  docs/
    endpoints.md    # 네이버 API 엔드포인트·파라미터·응답 필드 기록 (장중 E24~E28 포함)
    status.md       # 현재 상태·미검증 항목 (세션 인계용)
    positioning.md  # 주간 포지셔닝: 실행법·모델 가정·확정 규칙·미검증 항목
  scripts/
    intraday_loop.sh  # Actions 장중 루프 (3분 경계마다 intraday.py → 변경 시 커밋·푸시)
    options_loop.sh   # Actions 미국 옵션 루프 (5분 경계마다 options_live.py → options-data 브랜치 덮어쓰기) · options_guard.sh(중복 실행 판정)
  index.html        # 대시보드 화면 (Plotly CDN, 단일 파일)
  intraday.html     # 장중 화면 (index.html과 상호 링크)
  weekly.html       # 주간 포지셔닝 리포트 (라이트, 주차 드롭다운, Notion용 결론 복사)
  technical.html    # 기술적 지표 — 4개 지수 과열/과매도 위치 (쿨 라이트)
  options.html      # 미국 옵션 — 종목별 콜/풋·IV·스큐 (뉴트럴 라이트, 인라인 SVG)
  macro.html        # 매크로 지표 — 금리커브·정책기대 / 고용·인플레·경기 / 유동성 (뉴트럴 라이트, d3 CDN, 포인트 색 없음)
  .github/workflows/update.yml    # 매시 + 거래일 장중 15분
  .github/workflows/intraday.yml  # 평일 07:45 시작(+15분마다 예비)→08:00 대기, 오전(~12:10)·오후(~15:40) 3분 + 저녁(~20:05) 10분 루프
  .github/workflows/options.yml   # 미국 정규장 09:30~16:35 ET 5분 루프(평일, 30분마다 예비) → options-data 브랜치 → pages
  .github/workflows/pages.yml     # Pages Actions 배포 (봇 푸시 후 호출됨, options-data 브랜치의 옵션 스냅샷을 합침)
  .github/workflows/positioning.yml  # 주간 포지셔닝: KST 화~금 07:10 + 금요일분 토 06:30(예비 09:30)
  requirements.txt
```

## 주간 포지셔닝 (weekly.html)
- 범위: 미국 지수·VIX·금리·원자재·FX. CTA는 자체 추세추종 모델(실제 포지션 아님을 화면에 명시)
- 결론 = 데이터 성격 순 3블록(positioning/brief.py): (1) 관측 포지션(CFTC COT) — ES + 주간 ≥1σ 시장의 레버리지펀드·자산운용사 순포지션·주간 변화·σ, 사실만 (2) 관측 시장 상태(옵션) — SPX ATM IV30·25Δ 스큐·P/C·최대 콜·풋 OI 행사가, 지난주 대비 수치 (3) 추정(모델 기반, 제목에 '추정') — 딜러 감마·zero-gamma·CTA 포지션·전환가, 항목마다 가정 한 줄, 방향·레벨 위주 + 가장 가까운 기계적 임계값. 블록별 지난주 대비 '변화 없음' 표시. 주차 파일에 `brief` 저장. 해석·가격 전망·목표가 문장 금지. 근거 수치(report.py)도 같은 순서로 접어서. 페이지 섹션도 같은 순서(1 COT → 2 옵션 시장(관측, 맨 아래 CBOE Put/Call Ratio 독립 차트) → 3 추정: 3-1 딜러 감마 · 3-2 CTA · 3-3 교차)
- 블록마다 '쉽게 말하면' 해설(positioning/easy.py, 수치 템플릿·고정 문장 금지). 관측 블록은 관측값만, 추정 블록은 '모델상으로는 ~'. 종합 한 줄 = '관측: …. 모델상으로는 ….' — 딜러 감마=(a) zero-gamma 선 대비 위치 (b) 1%당 딜러 매매 규모 (c) 쿠션=지지선 아닌 자동 매수 흐름, 부호 전환 주는 원인 분해(지수 이동=복원 / 만기 소멸=복원 안 됨) (d) 되돌아가는 조건 · 다음 만기(월말·월물 중 가까운 것, 지났거나 0%면 생략), COT=주체·자산·방향·평소 주간 변동의 N배·순포지션 치우침, 전환가=지수 X% 하락 시 CTA 매도 시작선·전주 대비 안전/위험·감마와 합친 하방 쿠션 겹수, 옵션 시장=IV30(하루 %)·스큐·P/C·OI 집중 행사가 지난주 대비, 종합의 모델 부분은 감마 부호 바뀐 주에 '자동 매수 흐름 소멸/복원' + 하방 안전판 겹수. 전문용어는 괄호 설명
- 차트는 이중축 금지 → 위아래 분리. 상세 규칙·가정은 docs/positioning.md

## 수집 항목
1. 투자자별 순매수 (KOSPI/KOSDAQ): 개인·외국인·기관계·세부기관. 일별 시계열 누적 저장. KRX 기준 + NXT 별도(`investor_nxt_*`, 통합 구분 없음 → 화면에서 합산). 장중 카드·차트는 KRX+NXT 통합, 60일 분위는 KRX 단독
2. 외국인 순매수·순매도 상위 10종목 (KOSPI/KOSDAQ)
3. 미국 국채수익률 전 만기 (1M~30Y), 한국 국고 3Y/10Y
4. 환율: USD/KRW, USD/JPY, USD/CNH, EUR/USD, DXY
5. WTI, Brent, VIX

## 데이터 소스 우선순위와 폴백
- 1차: stock.naver.com/api/* (비문서화 JSON). 2차: yfinance / pykrx. 3차: FRED·ECOS 확정치
- pykrx는 KRX 로그인 요구로 현재 기본 비활성 (`fetch/run.py` DEFAULT_DISABLED, `--enable pykrx`로 켬). 투자자 순매수·상위종목은 naver 단일 소스
- 소스마다 값이 조금 다를 수 있다. 값을 섞지 말고, 각 레코드에 `source`와 `asof`(기준시각, KST ISO8601)를 항상 함께 저장한다
- 한 소스가 실패해도 화면이 깨지지 않아야 한다. 실패 항목은 이전 값 유지 + `stale: true` 표시

## 네이버 API 규칙
- HTML 파싱 금지. 화면이 호출하는 JSON 엔드포인트만 사용
- 엔드포인트 발견은 Playwright로 Network 요청을 캡처해서 docs/endpoints.md에 기록한 뒤, 실제 수집은 requests만 사용
- 요청 간격 1초 이상, User-Agent 일반 브라우저 값, 403/429 응답 시 즉시 중단하고 폴백으로 전환
- 각 수집 함수는 pandas DataFrame 반환, 실패 시 예외 대신 None 반환하고 로그 남김

## 기술적 지표 (technical.html)
- 목적: 네 지수의 과열/과매도 위치만 보는 화면. S&P500(^GSPC)·나스닥 종합(^IXIC)은 yfinance 일봉(`fetch/yf.py index_daily` → `data/series/spx.json`·`ixic.json`, 첫 수집 1년, 미국장 마감 16:20 ET 전 오늘 봉 제외), 코스피·코스닥은 기존 네이버 일봉(`kospi.json`·`kosdaq.json`) 재사용. update.yml 일별 배치(run.py)에 포함
- 지수별 3단 패널(x축 공유, 6개월 기본, range slider): 종가 + 50일 이평 점선 / 50일 이격도 + 110·90 / RSI(20, Wilder) + 70·30. 이격도·RSI 패널의 가로선은 이 참고선 두 줄씩만(연한 회색 점선, 격자선·중심선 없음, 네 지수 동일). 지표는 화면에서 자체 계산
- 배치 2×2(S&P500 | 나스닥 종합 / 코스피 | 코스닥), 제목 옆 현재 이격도·RSI, 상단 요약 카드 4개(지수·등락률·이격도·RSI·기준일 — 미국/한국 장 마감 기준일이 다름)

## 미국 옵션 (options.html)
- 목적: 미국 개별 종목·ETF 옵션의 콜/풋을 종목별로 보는 화면. 소스 = CBOE 지연 체인(15분 지연, 주간 포지셔닝과 같은 엔드포인트). 종목 = `data/options_watchlist.json`(SPY·QQQ·IWM + 대형 기술주 11개)
- 데이터 경로: CBOE가 브라우저의 직접 조회를 CORS로 막음(2026-11-15 확인) → `fetch/options_live.py`가 화면용 필드만 남긴 스냅샷(`data/options/{SYM}.json` + `index.json`, 1회 약 3.4MB)을 만들고 화면은 그것만 읽음. 스냅샷은 main에 커밋하지 않고 `options-data` 브랜치에 항상 커밋 1개로 덮어씀(main 이력이 커지지 않게) → `pages.yml`이 배포 때 합침
- 화면 3단: 시장 요약(합산 콜/풋 거래량·P/C·SPY 0DTE 비중·IV30 + 종목별 표) / 종목 상세(행사가별·만기별 콜/풋 미러 막대, 거래량↔미결제약정, 만기 필터, 행사가 범위 ±10/15/25%, 거래량 상위 계약) / IV·스큐(ATM IV·25Δ 풋/콜 IV·스큐·내재 변동폭, IV 스마일, ATM IV 기간구조)
- 지표는 전부 화면(JS)에서 스냅샷으로 계산. 정의는 `positioning/options.py`와 같다: 호가 필터(bid>0·ask>0·0.01<iv<3), 25Δ 스큐 = 잔존 10~60일 중 30일에 가장 가까운 만기, ATM IV = 현재가에 가까운 호가 4개 평균, 기준시각 표기 = chain_label. 다른 점: 합계에 당일 만기 포함(주간은 dte≥1). 정의를 바꾸면 화면 footer 문구도 같이 고칠 것
- 차트는 인라인 SVG(Plotly 미사용), 이중축 없음. 색은 아래 디자인 항목의 옵션 페이지 예외 참고

## 매크로 지표 (macro.html)
- 목적: 미국 매크로를 세 묶음으로 보는 화면. 1 금리커브·정책기대(10Y·2Y+2s10s 주간, 5·10·30Y 월간, FedWatch 회의별 확률 표) / 2 고용·인플레·경기(PCE·근원 PCE 전년 동월 대비, 실업률, 실질 GDP, ISM 제조업 PMI) / 3 유동성(미국 M2, SOFR·IORB 스프레드, 지준잔고·TGA). 숫자 타일 없음, 1·2번만 요약 문장
- 데이터: `data/macro/*.csv` + `meta.json`. **자동 수집 미연결 — 수동 갱신(주 1회)**. 2026-12-07 Claude 대화에서 만든 값을 그대로 옮김. run.py·update.yml과 무관(커밋 대상도 아님 → 사람이 직접 커밋)
  - FRED: yields(DGS2·5·10·30 일별, 2026-06~) · weekly(DGS10·DGS2 주간 평균, 2016~) · monthly(DGS5·10·30 월간 평균) · prices(PCEPI·PCEPILFE 지수 소수 둘째 자리 반올림 + UNRATE, 2015~) · gdp(A191RL1Q225SBEA·A191RO1Q156NBEA) · m2(M2SL, 2015~) · fundingw(SOFR 주간 평균 + IOER/IORB) · fedbal(WRESBAL·WTREGEN, 백만 달러)
  - fundingw의 rate는 추정: FRED 주말 값을 '목요일 시행' 가정으로 주간 평균 환산(2020-03 긴급 인하 2회만 실제 시행일 반영). 금리 변경 주의 스프레드는 몇 bp 틀릴 수 있음
  - pmi: ISM은 FRED에 없음. 2016-01~2022-09 = 다이이치생명경제연구소(DLRI) 월간 리포트 표·본문, 2022-10~ = MQL5 경제 캘린더 발표치. 개정 반영 시점이 섞여 최신 개정치와 0.1~0.5p 다른 달 있음(2017-05는 본문 54.8, 54.9일 가능성)
  - fedwatch: CME FedWatch 캡처 이미지에서 옮긴 값(meta.json `fedwatch_asof`). CME 무료 API 없음
  - 글로벌 M2 없음(공식 통계 없음, FRED 해외 M2는 유로존 2023-11·중국 2019-08·일본 2013-12에서 끊김)
- 계산은 전부 화면(JS): 전년 동월 대비 = 지수/12개월 전 − 1, 2s10s = 10Y − 2Y, SOFR−IORB(bp), 지준·TGA 십억 달러 환산. 정의를 바꾸면 각 패널 .src 문구도 같이 고칠 것
- 차트: d3 v7 CDN(Plotly 미사용), 검정·회색만. 이 페이지는 **이중축 사용**(좌축 선 + 우축 음영, 좌·우 눈금 수를 맞춰 격자 공유) — 사용자가 지정한 형식. GDP 막대는 ±10%에서 자르고 수치 표기
- 미검증/남은 일: (1) FRED 자동 수집(fetch/macro.py + update.yml, FRED_API_KEY로 일별 전체 이력) (2) 글로벌 M2 출처 (3) PMI를 블룸버그·인포맥스 시계열로 교체

## 화면 (index.html)
- 단일 HTML 파일. Plotly CDN. 빌드 도구 없음. data/*.json을 fetch로 읽음
- 레이아웃: 상단 카드 8개 → 메인 차트(외국인 일별 순매수 막대 + 20일 누적선, 우축 USD/KRW, 3개월 기본, range slider) → 2열 그리드(미국채 커브 오늘/1주전/1개월전, 10y·2y+2s10s, 국고 3y·10y, 환율 스파크라인 2×2, 유가 WTI·Brent, VIX+20일 이평(3개월 기본, range slider)) → 외국인 상위 종목 테이블 좌우
- 모든 값 옆에 소스·기준시각을 작은 회색 글씨로 표시
- 디자인: 모노톤, 페이지별 테마 구분 — **일별(index.html)=쿨 라이트(슬레이트 블루), 장중(intraday.html)=웜 라이트(세이지 그린)**. 주간(weekly.html)·기술적(technical.html)은 일별과 같은 쿨 라이트, 옵션(options.html)=뉴트럴 라이트(그레이)
  - 쿨 라이트(일별·주간): 배경 흰색~아주 밝은 회색, 글자 짙은 회색, 카드는 흰 배경+얇은 회색 테두리, 격자선 연한 회색, 소스·기준시각은 중간 회색. 포인트 색 슬레이트 블루(#7b93c4) 한 가지
  - 웜 라이트(장중): 배경 #f7f5f0, 카드 흰색+베이지 테두리 #e6e0d4, 격자선 #ebe6dc, 글자 #2f2b26, 소스·기준시각 #8a8378, 링크 글자 #3f6b4e. 포인트 색 세이지 그린(#5f8f6e) 한 가지(차트 선·막대·현재값 강조)
  - 뉴트럴 라이트(옵션): 배경 #f4f4f2, 카드 #fcfcfb+테두리 #e3e2de, 격자선 #ecebe7, 글자 #0b0b0b, 소스·기준시각 #8a8984. **예외로 포인트 색 두 가지**(콜 #3b6ea5 · 풋 #b07a3c) — 콜/풋 식별용이고 그 외 색은 쓰지 않음
  - 페이지마다 포인트 색은 위의 한 가지만(옵션 페이지의 콜/풋 2색만 예외), 보조선은 회색 계열. 그 외 보라·빨강 등 포인트 사용 금지. 상승/하락 구분은 색이 아니라 부호와 화살표로
  - 상단 상호 링크는 "일별 · 라이트(블루) / 장중 · 라이트(그린) / 주간 포지셔닝 · 라이트(블루) / 기술적 · 라이트(블루) / 옵션 · 라이트(그레이) / 매크로 · 라이트(그레이)"로 테마를 함께 표기
- 모바일 폭에서도 깨지지 않게 (카드 2열, 차트 1열)

## 배치 (GitHub Actions)
- 15분 간격, 한국 장중(평일 08:30~16:00 KST)은 매 15분, 그 외 시간은 1시간 간격. 휴장일은 fetch/market_day.py로 판정해 매시 정각만 실행
- 장중 페이지용 intraday.yml: 평일 08:00 KST 시작(NXT 프리마켓), 3분 간격 루프(수집·커밋·푸시), 15:40~20:05는 10분 간격(NXT 애프터마켓), 휴장일이면 잡 생략. cron 누락 대비 15분마다 예비 트리거 + 중복 실행 판정. 로컬(launchd) 실행은 쓰지 않음
- 미국 옵션용 options.yml: 평일 09:30~16:35 ET(15분 지연이라 종가 체인까지) 5분 간격 루프, 오전(~13:00)·오후 두 잡. cron은 UTC 고정이라 서머타임·표준시를 둘 다 덮고 스크립트가 ET로 대기·종료. 30분마다 예비 트리거 + scripts/options_guard.sh 중복 판정. 10:15 ET 이후에도 오늘 체결이 없으면 휴장으로 보고 종료. 스냅샷은 options-data 브랜치에만 푸시한 뒤 pages.yml 호출
- run.py 실행 후 data/ 변경분만 커밋·푸시. 변경 없으면 커밋하지 않음
- API 키(FRED 등)는 GitHub Secrets. 코드에 하드코딩 금지

## 작업 원칙
- 한 번에 한 단계씩: (1) 엔드포인트 확보 → (2) fetch 모듈 + 로컬 실행 검증 → (3) index.html → (4) Actions
- 각 단계 끝나면 실제로 실행해서 결과 파일을 보여주고 다음 단계로 넘어가기 전에 확인받기
- 검증 없이 "됐다"고 하지 말 것. 수치는 실제 출력값으로 보고
- 설명은 짧게, 결과와 수치 위주로
