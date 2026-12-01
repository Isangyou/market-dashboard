#!/usr/bin/env bash
# intraday.yml calendar 잡의 시작 판정. 출력: skip=true|false (GITHUB_OUTPUT 형식으로 stdout 마지막 줄)
#
# 수동(workflow_dispatch, mode=loop): 판정 없이 이 실행 외의 진행 중 intraday 실행을 전부 취소 → skip=false
# 스케줄:
#   0) 시작 창 밖이면 skip (07:45 이전 / 20:00 이후 KST).
#      GitHub schedule은 몇 시간씩 늦게 뜰 수 있음(12-01 03:58 실행 → 08:00까지 4시간 대기 후 잡 한도에 걸림)
#   1) 이 실행보다 먼저 시작해 아직 안 끝난 intraday 실행마다 죽었는지 판정
#      (a) 시작 후 START_MAX초(기본 1200=20분) 안에 첫 장중 커밋이 없으면 죽은 것
#      (b) 마지막 장중 커밋 후 IDLE_MAX초(기본 600=10분, 15:45 이후 저녁 10분 간격 잡은 1500) 지나면 죽은 것
#      (c) 예외: 07:45~08:05에 시작한 실행은 08:00까지 대기하므로 (a)의 기준을 08:00으로 둔다
#      '장중 커밋' = main의 data/intraday 커밋 중 그 실행 시작 이후 것
#   2) 죽은 실행은 gh run cancel(60초 무응답이면 force-cancel) → 새 루프 시작(skip=false)
#      살아 있는 실행이 하나라도 있으면 skip=true
# API 조회 실패 시 skip=false (루프가 안 도는 것보다 둘이 도는 편이 낫다: 스냅샷은 t 키로 병합되고 푸시 충돌은 루프가 복구)
# 필요 env: GH_TOKEN, REPO(owner/name), RUN_ID, EVENT(github.event_name)
# 테스트용 env: NOW(epoch 초)
set -uo pipefail
START_MAX="${START_MAX:-1200}"
log() { echo "[guard $(TZ=Asia/Seoul date -d "@$now" +%H:%M:%S)] $*" >&2; }
epoch() { date -d "$1" +%s; }
kst_hm() { TZ=Asia/Seoul date -d "@$1" +%H:%M; }
kst_at() { TZ=Asia/Seoul date -d "$(TZ=Asia/Seoul date -d "@$now" +%F) $1" +%s; }   # 오늘 HH:MM KST → epoch

now="${NOW:-$(date +%s)}"
EVENT="${EVENT:-schedule}"

cancel_run() {   # $1=run id
  gh run cancel "$1" -R "$REPO" >/dev/null 2>&1 || log "실행 $1 cancel 요청 실패(이미 끝났을 수 있음)"
  for _ in $(seq 1 12); do
    [[ "$(gh api "repos/$REPO/actions/runs/$1" --jq .status 2>/dev/null)" == completed ]] && { log "실행 $1 종료 확인"; return; }
    sleep "${CANCEL_POLL:-5}"
  done
  log "실행 $1 일반 취소 60초 무응답 → force-cancel"
  gh api -X POST "repos/$REPO/actions/runs/$1/force-cancel" >/dev/null || log "force-cancel 실패"
}

open=$(gh api "repos/$REPO/actions/workflows/intraday.yml/runs?per_page=50" \
  --jq ".workflow_runs[] | select(.status != \"completed\" and .id != $RUN_ID) | \"\(.id) \(.run_started_at)\"") \
  || { log "실행 목록 조회 실패 → 진행"; echo "skip=false"; exit 0; }

if [[ "$EVENT" == workflow_dispatch ]]; then
  if [[ -z "$open" ]]; then log "수동 실행: 진행 중인 다른 실행 없음 → 시작"; echo "skip=false"; exit 0; fi
  while read -r id _; do
    log "수동 실행: 기존 실행 $id 취소"
    cancel_run "$id"
  done <<< "$open"
  echo "skip=false"; exit 0
fi

hm=$(kst_hm "$now")
if [[ "$hm" < "07:45" || ! "$hm" < "20:00" ]]; then
  log "스케줄 실행이 시작 창(07:45~20:00 KST) 밖(${hm}) → GitHub cron 지연분으로 보고 건너뜀"
  echo "skip=true"; exit 0
fi

# 먼저 시작된 실행만 판정 대상 (나중 실행끼리 서로 취소하지 않도록)
open=$(awk -v me="$RUN_ID" '$1 < me' <<< "$open")
if [[ -z "$open" ]]; then log "먼저 시작된 실행 없음 → 진행"; echo "skip=false"; exit 0; fi

last=$(gh api "repos/$REPO/commits?sha=main&path=data/intraday&per_page=1" --jq '.[0].commit.committer.date // empty') \
  || { log "마지막 커밋 조회 실패 → 진행"; echo "skip=false"; exit 0; }
lc=0; [[ -n "$last" ]] && lc=$(epoch "$last")
(( lc > 0 )) && log "마지막 장중 커밋 $(TZ=Asia/Seoul date -d "@$lc" '+%m-%d %H:%M:%S') KST"

idle_max="${IDLE_MAX:-$( [[ "$hm" < "15:45" ]] && echo 600 || echo 1500 )}"
t0800=$(kst_at 08:00); t0745=$(kst_at 07:45); t0805=$(kst_at 08:05)

skip=false
while read -r id started; do
  st=$(epoch "$started")
  if (( lc >= st )); then
    idle=$(( now - lc ))
    if (( idle < idle_max )); then
      log "실행 $id: 마지막 커밋 ${idle}s 전 (<${idle_max}s) → 살아 있음, 이번 실행은 건너뜀"
      skip=true; continue
    fi
    log "실행 $id: 마지막 커밋 ${idle}s 전 (≥${idle_max}s) → 죽은 것 (b), 취소"
  else
    ref=$st; why="시작"
    if (( st >= t0745 && st <= t0805 )); then ref=$(( st > t0800 ? st : t0800 )); why="08:00(07:45~08:05 시작 예외)"; fi
    waited=$(( now - ref ))
    if (( waited < START_MAX )); then
      log "실행 $id: ${why} 기준 ${waited}s 경과, 첫 커밋 대기 중 (<${START_MAX}s) → 살아 있음, 이번 실행은 건너뜀"
      skip=true; continue
    fi
    log "실행 $id: ${why} 기준 ${waited}s 동안 첫 커밋 없음 (≥${START_MAX}s) → 죽은 것 (a), 취소"
  fi
  cancel_run "$id"
done <<< "$open"
echo "skip=$skip"
