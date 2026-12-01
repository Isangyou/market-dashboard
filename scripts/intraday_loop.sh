#!/usr/bin/env bash
# 장중 루프: 3분 경계마다 fetch.intraday 실행 → data/intraday 변경 시 커밋·푸시.
# 사용: scripts/intraday_loop.sh <종료 HH:MM KST> [inclusive]
#   inclusive 를 주면 종료 시각 회차까지 실행 (오후 잡 15:40 포함용).
#   종료 시각이 3분 경계가 아니어도(15:40) 그 시각에 마지막 1회를 돈다
#   ONCE=1  → 시각과 무관하게 1회만 실행하고 종료 (수동 점검용)
#   FORCE=1 → intraday.py --force (거래일·시간 조건 무시, 최근 거래일 기록)
#   WAIT_UNTIL=HH:MM → 루프 시작 전 그 시각(KST)까지 대기 (cron 07:45 → 08:00 시작, NXT 프리마켓)
#   INTERVAL=초 → 회차 간격 (기본 180. 저녁 애프터마켓 잡은 600)
#   GH_TOKEN 이 있으면 푸시 후 pages.yml 배포 호출
#   FETCH_CMD → 수집 명령 (기본 python -m fetch.intraday. 로컬 드라이런용)
#
# 워치독 (2026-12-01 장애 이후):
#   - 수집 1회 FETCH_TIMEOUT초 초과 → kill(rc=124), 다음 회차
#   - 매 회차 전 작업 트리를 origin/main에 맞춤: 중단된 rebase가 남아 있으면 abort 후 reset.
#     (10-06·12-01: 오래된 커밋으로 시작한 잡의 pull --rebase 충돌이 그대로 남아
#      충돌 표시가 든 JSON을 다음 회차들이 읽다가 매번 JSONDecodeError → 루프는 도는데 푸시 0회)
#   - 푸시 3회 연속 실패 → git fetch + reset --hard origin/main 후 다시 수집·커밋·푸시(3회).
#     그래도 실패면 exit 1 → 잡 실패, 다음 예비 트리거의 죽은 루프 판정이 새 루프를 띄움
set -uo pipefail
INTERVAL="${INTERVAL:-180}"   # 초. 기본 3분 경계(:00,:03,…)마다 실행
FETCH_TIMEOUT="${FETCH_TIMEOUT:-150}"   # 초. 수집 1회 상한 (넘으면 종료코드 124로 끊고 다음 회차)
END="${1:?종료 시각 HH:MM}"
INCLUSIVE="${2:-}"
ONCE="${ONCE:-}"
read -r -a FETCH <<< "${FETCH_CMD:-python -m fetch.intraday}"
[[ -n "${FORCE:-}" ]] && FETCH+=(--force)
kst() { TZ=Asia/Seoul date "+$1"; }
# 단계별 로그: [HH:MM:SS] #회차 단계 메시지 (장애 원인 추적용, 2026-09-28 pm 잡 무응답 이후)
step() { echo "[$(kst %H:%M:%S)] #${n:-0} $*"; }
running() {
  local now; now="$(kst %H:%M)"
  if [[ -n "$INCLUSIVE" ]]; then [[ ! "$now" > "$END" ]]; else [[ "$now" < "$END" ]]; fi
}

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

# 중단된 rebase 정리 + origin/main 최신으로 (checkout은 실행을 만든 시점의 커밋이라 오후·저녁 잡은 몇 시간 뒤처져 있음)
sync_main() {
  if [[ -d .git/rebase-merge || -d .git/rebase-apply ]]; then
    echo "::warning::중단된 rebase 발견 → abort"; git rebase --abort 2>/dev/null || true
  fi
  git fetch -q origin main && git reset -q --hard origin/main && step "작업 트리 = origin/main $(git rev-parse --short HEAD)"
}

# pull --rebase + push 최대 3회. 실패할 때마다 rebase를 abort해 충돌 표시를 남기지 않는다
push_3() {
  local i t1
  for i in 1 2 3; do
    t1=$(date +%s)
    if git pull -q --rebase --autostash origin main && git push -q origin HEAD:main; then
      pushed=$((pushed + 1))
      step "push 성공 (시도 $i, $(( $(date +%s) - t1 ))s, 누적 ${pushed}회)"
      # 봇 푸시는 push 이벤트를 만들지 않으므로 Pages 배포를 직접 호출
      if [[ -n "${GH_TOKEN:-}" ]]; then gh workflow run pages.yml --ref main || echo "::warning::pages 배포 호출 실패"; fi
      return 0
    fi
    git rebase --abort 2>/dev/null || true
    echo "::warning::push 실패 (시도 $i/3, $(( $(date +%s) - t1 ))s), 5초 후 재시도"; sleep "${PUSH_RETRY_SLEEP:-5}"
  done
  return 1
}

run_fetch() {
  local t0; t0=$(date +%s); step "fetch 시작 (timeout ${FETCH_TIMEOUT}s)"
  timeout "$FETCH_TIMEOUT" "${FETCH[@]}"
  rc=$?
  step "fetch 끝 rc=$rc $(( $(date +%s) - t0 ))s"
}

commit_if_changed() {   # 0 = 커밋함, 1 = 변경 없음
  git add data/intraday
  git diff --cached --quiet && return 1
  git commit -q -m "intraday: $(kst '%Y-%m-%d %H:%M') KST"
  step "commit $(git rev-parse --short HEAD)"
}

n=0; pushed=0

if [[ -n "${WAIT_UNTIL:-}" ]]; then
  echo "$(kst %H:%M:%S) KST → ${WAIT_UNTIL}까지 대기"
  while [[ "$(kst %H:%M)" < "$WAIT_UNTIL" ]]; do sleep 15; done
  echo "$(kst %H:%M:%S) KST 대기 종료, 루프 시작"
fi

while [[ -n "$ONCE" && $n -eq 0 ]] || { [[ -z "$ONCE" ]] && running; }; do
  n=$((n + 1))
  echo "::group::[$(kst '%H:%M:%S')] #$n intraday"
  # 매 회차 origin/main 최신 파일 위에서 수집 → 다른 실행·수동 once와 겹쳐도 rebase 충돌이 거의 없음
  sync_main || echo "::warning::origin/main 동기화 실패 (현재 트리로 진행)"
  run_fetch
  echo "::endgroup::"
  if [[ $rc -eq 0 ]]; then
    if commit_if_changed; then
      if ! push_3; then
        echo "::warning::push 3회 연속 실패 → git fetch + reset --hard origin/main 후 다시 수집"
        sync_main || true
        run_fetch
        if [[ $rc -eq 0 ]] && commit_if_changed; then
          if ! push_3; then
            echo "::error::reset 후에도 push 3회 실패 → 루프 종료(exit 1). 예비 트리거가 새 루프를 띄움"
            exit 1
          fi
        else
          step "reset 후 재수집 rc=$rc, 커밋할 변경 없음 → 다음 회차"
        fi
      fi
    else
      step "변경 없음 → 커밋 생략"
    fi
  elif [[ $rc -eq 124 ]]; then
    echo "::warning::fetch.intraday ${FETCH_TIMEOUT}초 초과로 중단"
  elif [[ $rc -ne 3 ]]; then
    echo "::warning::fetch.intraday 종료코드 $rc"
  fi
  [[ -n "$ONCE" ]] && break
  # 다음 3분 경계까지 대기 (경계 +5초: API 반영 여유)
  now_s=$(date +%s)
  next=$(( now_s - now_s % INTERVAL + INTERVAL + 5 ))
  # inclusive: 종료 시각이 경계 사이에 있으면(15:39 → 15:40 → 15:42) 종료 시각에 한 번 더
  if [[ -n "$INCLUSIVE" ]]; then
    end_s=$(( $(TZ=Asia/Seoul date -d "$END" +%s) + 5 ))
    (( now_s < end_s && end_s < next )) && next=$end_s
  fi
  step "대기 $(( next - now_s ))s → $(TZ=Asia/Seoul date -d "@$next" +%H:%M:%S)"
  sleep $(( next - now_s ))
done
echo "루프 종료 $(kst %H:%M) KST · 실행 ${n}회 · 푸시 ${pushed}회"
