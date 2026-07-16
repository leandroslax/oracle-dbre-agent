#!/bin/bash

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CONFIG_FILE="${1:-$ROOT_DIR/config/MLGLNXPORA01.env}"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "Config file not found: $CONFIG_FILE" >&2
  exit 1
fi

# shellcheck disable=SC1090
. "$CONFIG_FILE"

export ORACLE_SID ORACLE_HOME NLS_LANG
export PATH="$ORACLE_HOME/bin:$PATH"

RUN_ID="$(date '+%Y%m%d_%H%M%S')"
OUTPUT_DIR="$ROOT_DIR/output/$HOSTNAME_ALVO/$RUN_ID"
LATEST_DIR="$ROOT_DIR/output/latest"
TMP_DIR="$OUTPUT_DIR/tmp"

mkdir -p "$OUTPUT_DIR" "$TMP_DIR" "$LATEST_DIR"

RUN_LOG="$OUTPUT_DIR/run.log"
METRICS_JSON="$OUTPUT_DIR/metrics.json"
FINDINGS_JSON="$OUTPUT_DIR/findings.json"
RECOMMENDATIONS_JSON="$OUTPUT_DIR/recommendations.json"
ACTION_PLAN="$OUTPUT_DIR/action_plan.md"

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$RUN_LOG"
}

json_escape() {
  sed \
    -e 's/\\/\\\\/g' \
    -e 's/"/\\"/g' \
    -e 's/	/\\t/g' \
    -e ':a;N;$!ba;s/\r/\\r/g;s/\n/\\n/g'
}

append_finding() {
  CHECK="$1"
  SEVERITY="$2"
  MESSAGE="$3"
  RUNBOOK="$4"
  REQUIRES_APPROVAL="${5:-true}"

  if [ "$FINDING_COUNT" -gt 0 ]; then
    echo "," >> "$FINDINGS_JSON"
  fi

  ESC_MESSAGE="$(printf '%s' "$MESSAGE" | json_escape)"
  cat >> "$FINDINGS_JSON" <<EOF
  {
    "check": "$CHECK",
    "sid": "$ORACLE_SID",
    "severity": "$SEVERITY",
    "message": "$ESC_MESSAGE",
    "recommended_runbook": "$RUNBOOK",
    "requires_approval": $REQUIRES_APPROVAL,
    "auto_execute": false
  }
EOF
  FINDING_COUNT=$((FINDING_COUNT + 1))
}

run_sql_file() {
  SQL_FILE="$1"
  OUT_FILE="$2"

  if [ ! -x "$SQLPLUS" ]; then
    echo "sqlplus not executable: $SQLPLUS" > "$OUT_FILE"
    return 1
  fi

  "$SQLPLUS" -S "/ as sysdba" @"$SQL_FILE" > "$OUT_FILE" 2>&1
}

run_sql_text() {
  OUT_FILE="$1"
  shift
  SQL_FILE="$TMP_DIR/sql_$(date '+%s%N').sql"
  {
    echo "set pages 0 feedback off heading off verify off echo off trimspool on lines 32767"
    printf '%s\n' "$@"
    echo "exit"
  } > "$SQL_FILE"
  run_sql_file "$SQL_FILE" "$OUT_FILE"
}

detect_archive_path() {
  OUT="$TMP_DIR/archive_dest.out"
  run_sql_text "$OUT" \
    "select destination from v\$archive_dest where status='VALID' and target='PRIMARY' and destination is not null and rownum=1;"
  ARCHIVE_DETECTED="$(grep -v '^$' "$OUT" | head -1 | sed 's/^ *//;s/ *$//')"
  if [ -n "$ARCHIVE_DETECTED" ]; then
    echo "$ARCHIVE_DETECTED" | sed 's/^LOCATION=//'
  else
    echo ""
  fi
}

detect_alert_log() {
  OUT="$TMP_DIR/diag_trace.out"
  run_sql_text "$OUT" \
    "select value from v\$diag_info where name = 'Diag Trace';"
  TRACE_DIR="$(grep -v '^$' "$OUT" | grep -v '^Elapsed:' | head -1 | sed 's/^ *//;s/ *$//')"
  if [ -n "$TRACE_DIR" ] && [ -d "$TRACE_DIR" ]; then
    ALERT_FILE="$TRACE_DIR/alert_${ORACLE_SID}.log"
    if [ -f "$ALERT_FILE" ]; then
      echo "$ALERT_FILE"
      return
    fi
    find "$TRACE_DIR" -maxdepth 1 -type f -name 'alert*.log' 2>/dev/null | head -1
  fi
}

file_age_hours() {
  PATH_TO_CHECK="$1"
  PATTERN="$2"
  if [ ! -d "$PATH_TO_CHECK" ]; then
    echo "999999"
    return
  fi
  LAST_EPOCH="$(find "$PATH_TO_CHECK" -type f -name "$PATTERN" -printf '%T@\n' 2>/dev/null | sort -nr | head -1 | cut -d. -f1)"
  if [ -z "$LAST_EPOCH" ]; then
    echo "999999"
    return
  fi
  NOW_EPOCH="$(date '+%s')"
  echo $(( (NOW_EPOCH - LAST_EPOCH) / 3600 ))
}

newest_file_age_hours() {
  PATH_TO_CHECK="$1"
  if [ ! -d "$PATH_TO_CHECK" ]; then
    echo "999999"
    return
  fi
  LAST_EPOCH="$(find "$PATH_TO_CHECK" -type f -printf '%T@\n' 2>/dev/null | sort -nr | head -1 | cut -d. -f1)"
  if [ -z "$LAST_EPOCH" ]; then
    echo "999999"
    return
  fi
  NOW_EPOCH="$(date '+%s')"
  echo $(( (NOW_EPOCH - LAST_EPOCH) / 3600 ))
}

newest_file_path() {
  PATH_TO_CHECK="$1"
  PATTERN="$2"
  if [ ! -d "$PATH_TO_CHECK" ]; then
    echo ""
    return
  fi
  find "$PATH_TO_CHECK" -type f -name "$PATTERN" -printf '%T@|%p\n' 2>/dev/null | sort -nr | head -1 | cut -d'|' -f2-
}

file_mtime_text() {
  PATH_TO_CHECK="$1"
  if [ -n "$PATH_TO_CHECK" ] && [ -f "$PATH_TO_CHECK" ]; then
    date -r "$PATH_TO_CHECK" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "N/A"
  else
    echo "N/A"
  fi
}

datapump_log_status() {
  LOG_FILE="$1"
  if [ -z "$LOG_FILE" ] || [ ! -f "$LOG_FILE" ]; then
    echo "NO_LOG"
    return
  fi
  if grep -Eqi '(^|[^A-Z])(ORA-|UDE-|EXP-|IMP-)[0-9]+' "$LOG_FILE"; then
    echo "FAILED"
    return
  fi
  if grep -Eqi 'successfully completed|successfully loaded/unloaded|job .* successfully completed' "$LOG_FILE"; then
    echo "COMPLETED"
    return
  fi
  echo "UNKNOWN"
}

min_age() {
  A="$1"
  B="$2"
  if [ "$A" -le "$B" ]; then
    echo "$A"
  else
    echo "$B"
  fi
}

fs_free_pct() {
  PATH_TO_CHECK="$1"
  if [ ! -e "$PATH_TO_CHECK" ]; then
    echo "-1"
    return
  fi
  df -P "$PATH_TO_CHECK" 2>/dev/null | awk 'NR==2 { gsub("%","",$5); print 100-$5 }'
}

log "Starting Oracle DBRE collection"
log "Config: $CONFIG_FILE"

FINDING_COUNT=0
cat > "$FINDINGS_JSON" <<EOF
[
EOF

COLLECTED_AT="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
SERVER_HOSTNAME="$(hostname)"
OS_INFO="$(cat /etc/redhat-release 2>/dev/null || uname -a)"
OS_CPU_COUNT="$(getconf _NPROCESSORS_ONLN 2>/dev/null || grep -c '^processor' /proc/cpuinfo 2>/dev/null || echo 0)"
OS_CPU_MODEL="$(awk -F': ' '/model name/{print $2; exit}' /proc/cpuinfo 2>/dev/null)"
[ -n "$OS_CPU_MODEL" ] || OS_CPU_MODEL="N/A"
OS_MEM_TOTAL_MB="$(awk '/MemTotal:/ {printf "%.0f", $2/1024}' /proc/meminfo 2>/dev/null)"
OS_MEM_AVAILABLE_MB="$(awk '/MemAvailable:/ {printf "%.0f", $2/1024}' /proc/meminfo 2>/dev/null)"
if [ -z "$OS_MEM_AVAILABLE_MB" ]; then
  OS_MEM_AVAILABLE_MB="$(awk '/MemFree:/ {printf "%.0f", $2/1024}' /proc/meminfo 2>/dev/null)"
fi
[ -n "$OS_MEM_TOTAL_MB" ] || OS_MEM_TOTAL_MB=0
[ -n "$OS_MEM_AVAILABLE_MB" ] || OS_MEM_AVAILABLE_MB=0
OS_MEM_USED_MB=$((OS_MEM_TOTAL_MB - OS_MEM_AVAILABLE_MB))
if [ "$OS_MEM_USED_MB" -lt 0 ]; then OS_MEM_USED_MB=0; fi

INSTANCE_STATUS="UNKNOWN"
if ps -ef | grep "[p]mon_${ORACLE_SID}" >/dev/null 2>&1; then
  INSTANCE_STATUS="RUNNING"
else
  append_finding "instance_status" "critical" "Oracle instance $ORACLE_SID is not running on $SERVER_HOSTNAME." "instance_down" "true"
fi

LISTENER_STATUS="UNKNOWN"
LISTENER_OUT="$TMP_DIR/listener_status.out"
if [ -x "$LSNRCTL" ]; then
  "$LSNRCTL" status > "$LISTENER_OUT" 2>&1
  if grep -qi "Services Summary\|STATUS of the LISTENER" "$LISTENER_OUT"; then
    LISTENER_STATUS="OK"
  else
    LISTENER_STATUS="WARNING"
    append_finding "listener_status" "warning" "Listener status command did not return a healthy status." "listener_down" "true"
  fi
else
  LISTENER_STATUS="NOT_FOUND"
  append_finding "listener_status" "warning" "lsnrctl not executable: $LSNRCTL." "listener_down" "true"
fi

if [ "$ARCHIVE_PATH" = "AUTO" ] || [ -z "$ARCHIVE_PATH" ]; then
  ARCHIVE_PATH_RESOLVED="$(detect_archive_path)"
else
  ARCHIVE_PATH_RESOLVED="$ARCHIVE_PATH"
fi

ALERT_LOG_PATH="$(detect_alert_log)"
ALERT_OUT="$TMP_DIR/alert_errors.out"
if [ -n "$ALERT_LOG_PATH" ] && [ -f "$ALERT_LOG_PATH" ]; then
  grep -Ei 'ORA-00600|ORA-07445|ORA-04030|ORA-04031|ORA-01555|ORA-01652|ORA-01653|ORA-01654|ORA-00313|ORA-00312|ORA-01110|ORA-01157|ORA-01187|ORA-01578|ORA-19502|ORA-19809|ORA-19815|ORA-270' "$ALERT_LOG_PATH" 2>/dev/null | tail -50 > "$ALERT_OUT"
else
  : > "$ALERT_OUT"
fi

TABLESPACES_OUT="$TMP_DIR/tablespaces.out"
run_sql_file "$ROOT_DIR/sql/tablespaces.sql" "$TABLESPACES_OUT"

LOCKS_OUT="$TMP_DIR/locks.out"
run_sql_file "$ROOT_DIR/sql/locks.sql" "$LOCKS_OUT"

JOBS_OUT="$TMP_DIR/jobs.out"
run_sql_file "$ROOT_DIR/sql/jobs.sql" "$JOBS_OUT"

RMAN_OUT="$TMP_DIR/rman_status.out"
run_sql_file "$ROOT_DIR/sql/rman_status.sql" "$RMAN_OUT"

DATAFILES_OUT="$TMP_DIR/datafiles.out"
run_sql_file "$ROOT_DIR/sql/datafiles.sql" "$DATAFILES_OUT"

MEMORY_OUT="$TMP_DIR/memory.out"
run_sql_file "$ROOT_DIR/sql/memory.sql" "$MEMORY_OUT"

DATABASE_OVERVIEW_OUT="$TMP_DIR/database_overview.out"
run_sql_file "$ROOT_DIR/sql/database_overview.sql" "$DATABASE_OVERVIEW_OUT"

TOP_TABLES_OUT="$TMP_DIR/top_tables.out"
run_sql_file "$ROOT_DIR/sql/top_tables.sql" "$TOP_TABLES_OUT"

TABLESPACE_FRAGMENTATION_OUT="$TMP_DIR/tablespace_fragmentation.out"
run_sql_file "$ROOT_DIR/sql/tablespace_fragmentation.sql" "$TABLESPACE_FRAGMENTATION_OUT"

PERFORMANCE_LIGHT_OUT="$TMP_DIR/performance_light.out"
run_sql_file "$ROOT_DIR/sql/performance_light.sql" "$PERFORMANCE_LIGHT_OUT"

STATS_HEALTH_OUT="$TMP_DIR/stats_health.out"
run_sql_file "$ROOT_DIR/sql/stats_health.sql" "$STATS_HEALTH_OUT"

SEGMENT_GROWTH_OUT="$TMP_DIR/segment_growth.out"
run_sql_file "$ROOT_DIR/sql/segment_growth.sql" "$SEGMENT_GROWTH_OUT"

TOPSQL_OUT="$TMP_DIR/top_sql.out"
run_sql_file "$ROOT_DIR/sql/top_sql.sql" "$TOPSQL_OUT"

INDEX_CANDIDATES_OUT="$TMP_DIR/index_candidates.out"
run_sql_file "$ROOT_DIR/sql/index_candidates.sql" "$INDEX_CANDIDATES_OUT"

INDEX_RECOMMENDATIONS_OUT="$TMP_DIR/index_recommendations.out"
run_sql_file "$ROOT_DIR/sql/index_recommendations.sql" "$INDEX_RECOMMENDATIONS_OUT"

QUERY_RECOMMENDATIONS_OUT="$TMP_DIR/query_recommendations.out"
run_sql_file "$ROOT_DIR/sql/query_recommendations.sql" "$QUERY_RECOMMENDATIONS_OUT"

PROFILES_OUT="$TMP_DIR/profiles.out"
run_sql_file "$ROOT_DIR/sql/profiles.sql" "$PROFILES_OUT"

HEALTH_OUT="$TMP_DIR/health.out"
run_sql_file "$ROOT_DIR/sql/health.sql" "$HEALTH_OUT"

while IFS='|' read -r CHECK_NAME TS_NAME USED_PCT FREE_GB TOTAL_GB MAX_GB GROWTH_GB EFFECTIVE_FREE_GB EFFECTIVE_USED_PCT AUTOEXTEND_FILES TOTAL_FILES; do
  [ "$CHECK_NAME" = "TABLESPACE" ] || continue
  USED_INT="${EFFECTIVE_USED_PCT%.*}"
  if [ -z "$USED_INT" ]; then USED_INT=0; fi
  if [ "$USED_INT" -ge "$TABLESPACE_CRITICAL_PCT" ]; then
    append_finding "tablespace_usage" "critical" "Tablespace $TS_NAME is ${USED_PCT}% used now, but ${EFFECTIVE_USED_PCT}% used considering autoextend. Free now: ${FREE_GB} GB. Effective free: ${EFFECTIVE_FREE_GB} GB. Current size: ${TOTAL_GB} GB. Can grow to: ${MAX_GB} GB. Autoextend files: ${AUTOEXTEND_FILES}/${TOTAL_FILES}." "add_datafile" "true"
  elif [ "$USED_INT" -ge "$TABLESPACE_WARNING_PCT" ]; then
    append_finding "tablespace_usage" "warning" "Tablespace $TS_NAME is ${USED_PCT}% used now, but ${EFFECTIVE_USED_PCT}% used considering autoextend. Free now: ${FREE_GB} GB. Effective free: ${EFFECTIVE_FREE_GB} GB. Current size: ${TOTAL_GB} GB. Can grow to: ${MAX_GB} GB. Autoextend files: ${AUTOEXTEND_FILES}/${TOTAL_FILES}." "add_datafile" "true"
  fi
done < "$TABLESPACES_OUT"

while IFS='|' read -r CHECK_NAME SID USERNAME BLOCKING_SID WAIT_MINUTES EVENT; do
  [ "$CHECK_NAME" = "LOCK" ] || continue
  WAIT_INT="${WAIT_MINUTES%.*}"
  if [ -z "$WAIT_INT" ]; then WAIT_INT=0; fi
  if [ "$WAIT_INT" -ge "$LOCK_WARNING_MINUTES" ]; then
    append_finding "blocking_session" "warning" "Session $SID user $USERNAME is blocked by $BLOCKING_SID for ${WAIT_MINUTES} minutes. Event: $EVENT." "diagnose_lock" "true"
  fi
done < "$LOCKS_OUT"

while IFS='|' read -r CHECK_NAME JOB_NAME STATUS ERROR_MSG; do
  [ "$CHECK_NAME" = "JOB_FAILED" ] || continue
  append_finding "oracle_job_failed" "warning" "Oracle Scheduler job $JOB_NAME has recent status $STATUS. $ERROR_MSG" "diagnose_job" "true"
done < "$JOBS_OUT"

PROFILE_RISK_COUNT="$(awk -F'|' '$1=="PROFILE_RISK"{count++} END{print count+0}' "$PROFILES_OUT")"
if [ "$PROFILE_RISK_COUNT" -gt 0 ]; then
  PROFILE_RISK_NAMES="$(awk -F'|' '$1=="PROFILE_RISK"{seen[$2]=1} END{sep=""; for (profile in seen) {printf "%s%s", sep, profile; sep=", "}}' "$PROFILES_OUT")"
  append_finding "profile_security" "warning" "$PROFILE_RISK_COUNT risky profile settings detected for profile(s): $PROFILE_RISK_NAMES. See Profiles e Seguranca for exact parameters and approved command drafts." "review_profile" "true"
fi

INDEX_COUNT="$(awk -F'|' '$1=="INDEX_CANDIDATE"{count++} END{print count+0}' "$INDEX_CANDIDATES_OUT")"
if [ "$INDEX_COUNT" -gt 0 ]; then
  INDEX_REC_COUNT="$(awk -F'|' '$1=="INDEX_RECOMMENDATION"{count++} END{print count+0}' "$INDEX_RECOMMENDATIONS_OUT")"
  append_finding "index_candidates" "info" "$INDEX_COUNT SQL plan entries with frequent FULL TABLE ACCESS were detected for DBA review. $INDEX_REC_COUNT CREATE INDEX draft(s) were generated only where predicate columns could be inferred." "review_index_candidates" "true"
fi

ALERT_CRITICAL_COUNT="$(awk 'BEGIN{IGNORECASE=1} /ORA-00600|ORA-07445|ORA-04030|ORA-04031|ORA-00313|ORA-01157|ORA-01578|ORA-19809|ORA-19815|ORA-270/{c++} END{print c+0}' "$ALERT_OUT" 2>/dev/null)"
ALERT_WARNING_COUNT="$(awk 'BEGIN{IGNORECASE=1} /ORA-01555|ORA-01652|ORA-01653|ORA-01654|ORA-00312|ORA-01110|ORA-01187|ORA-19502/{c++} END{print c+0}' "$ALERT_OUT" 2>/dev/null)"
if [ "$ALERT_CRITICAL_COUNT" -gt 0 ]; then
  append_finding "alert_log_errors" "critical" "$ALERT_CRITICAL_COUNT erro(s) ORA critico(s) de banco detectado(s) no alert log $ALERT_LOG_PATH." "review_alert_log" "true"
elif [ "$ALERT_WARNING_COUNT" -gt 0 ]; then
  append_finding "alert_log_errors" "warning" "$ALERT_WARNING_COUNT erro(s) ORA de banco detectado(s) no alert log $ALERT_LOG_PATH." "review_alert_log" "true"
fi

RMAN_LOG_AGE="$(file_age_hours "$RMAN_PATH" "*.log")"
RMAN_FILE_AGE="$(newest_file_age_hours "$RMAN_PATH")"
RMAN_DB_AGE="$(awk -F'|' '$1=="RMAN_LAST_BACKUP_AGE"{print int($2); exit}' "$RMAN_OUT")"
if [ -z "$RMAN_DB_AGE" ]; then RMAN_DB_AGE=999999; fi
RMAN_LAST_SUCCESS_TIME="$(awk -F'|' '$1=="RMAN_LAST_SUCCESS"{print $2; exit}' "$RMAN_OUT")"
RMAN_RECENT_BAD_STATUS_COUNT="$(awk -F'|' '$1=="RMAN_RECENT_BAD_STATUS_COUNT"{print int($2); exit}' "$RMAN_OUT")"
if [ -z "$RMAN_RECENT_BAD_STATUS_COUNT" ]; then RMAN_RECENT_BAD_STATUS_COUNT=0; fi
RMAN_LAST_BAD_STATUS_LINE="$(awk -F'|' '$1=="RMAN_LAST_BAD_STATUS"{print $2 "|" $3 "|" $4 "|" $5; exit}' "$RMAN_OUT")"
RMAN_AGE="$(min_age "$(min_age "$RMAN_LOG_AGE" "$RMAN_FILE_AGE")" "$RMAN_DB_AGE")"
if [ ! -d "$RMAN_PATH" ]; then
  append_finding "rman_path" "critical" "RMAN path does not exist: $RMAN_PATH." "rman_failed" "true"
elif [ "$RMAN_AGE" -gt "$BACKUP_MAX_AGE_HOURS" ]; then
  append_finding "rman_backup_age" "critical" "Nenhuma evidencia recente de backup RMAN concluido com sucesso foi encontrada em $RMAN_PATH ou v\$rman_status dentro de ${BACKUP_MAX_AGE_HOURS} horas." "rman_failed" "true"
fi
if [ "$RMAN_RECENT_BAD_STATUS_COUNT" -gt 0 ]; then
  append_finding "rman_bad_status" "critical" "$RMAN_RECENT_BAD_STATUS_COUNT operacao(oes) RMAN de backup/restore nos ultimos 7 dias terminaram sem status COMPLETED. Ultimo status ruim: $RMAN_LAST_BAD_STATUS_LINE." "rman_failed" "true"
fi

DATAPUMP_AGE="$(file_age_hours "$DATAPUMP_PATH" "*.dmp")"
DATAPUMP_LOG_DIR="${DATAPUMP_LOG_PATH:-}"
if [ -z "$DATAPUMP_LOG_DIR" ]; then
  if [ -d "$DATAPUMP_PATH/log" ]; then
    DATAPUMP_LOG_DIR="$DATAPUMP_PATH/log"
  else
    DATAPUMP_LOG_DIR="$DATAPUMP_PATH"
  fi
fi
DATAPUMP_LOG_FILE="$(newest_file_path "$DATAPUMP_LOG_DIR" "*.log")"
DATAPUMP_LOG_AGE="$(file_age_hours "$DATAPUMP_LOG_DIR" "*.log")"
DATAPUMP_LOG_TIME="$(file_mtime_text "$DATAPUMP_LOG_FILE")"
DATAPUMP_LOG_STATUS="$(datapump_log_status "$DATAPUMP_LOG_FILE")"
if [ ! -d "$DATAPUMP_PATH" ]; then
  append_finding "datapump_path" "warning" "Data Pump path does not exist: $DATAPUMP_PATH." "datapump_failed" "true"
elif [ "$DATAPUMP_AGE" -gt "$DATAPUMP_MAX_AGE_HOURS" ]; then
  append_finding "datapump_age" "warning" "No recent Data Pump dump found in $DATAPUMP_PATH within ${DATAPUMP_MAX_AGE_HOURS} hours." "datapump_failed" "true"
elif [ "$DATAPUMP_LOG_STATUS" = "FAILED" ]; then
  append_finding "datapump_failed_status" "warning" "O log mais recente do Data Pump contem erros ORA/UDE/EXP/IMP: $DATAPUMP_LOG_FILE." "datapump_failed" "true"
elif [ "$DATAPUMP_LOG_STATUS" = "UNKNOWN" ]; then
  append_finding "datapump_unknown_status" "warning" "O log mais recente do Data Pump nao contem mensagem clara de conclusao com sucesso: $DATAPUMP_LOG_FILE." "datapump_failed" "true"
elif [ "$DATAPUMP_LOG_STATUS" = "NO_LOG" ]; then
  append_finding "datapump_log_missing" "warning" "Nenhum log de Data Pump foi encontrado em $DATAPUMP_LOG_DIR para confirmar conclusao com sucesso." "datapump_failed" "true"
fi

for FS_PATH in "$RMAN_PATH" "$DATAPUMP_PATH" "$ARCHIVE_PATH_RESOLVED"; do
  [ -n "$FS_PATH" ] || continue
  FREE_PCT="$(fs_free_pct "$FS_PATH")"
  [ "$FREE_PCT" = "-1" ] && continue
  if [ "$FREE_PCT" -le "$FILESYSTEM_CRITICAL_FREE_PCT" ]; then
    append_finding "filesystem_free" "critical" "Filesystem for $FS_PATH has only ${FREE_PCT}% free." "filesystem_full" "true"
  elif [ "$FREE_PCT" -le "$FILESYSTEM_WARNING_FREE_PCT" ]; then
    append_finding "filesystem_free" "warning" "Filesystem for $FS_PATH has only ${FREE_PCT}% free." "filesystem_full" "true"
  fi
done

cat >> "$FINDINGS_JSON" <<EOF
]
EOF

TABLESPACES_JSON="$(awk -F'|' '$1=="TABLESPACE"{printf "%s{\"name\":\"%s\",\"used_pct\":%s,\"free_gb\":%s,\"total_gb\":%s,\"max_gb\":%s,\"growth_gb\":%s,\"effective_free_gb\":%s,\"effective_used_pct\":%s,\"autoextend_files\":%s,\"total_files\":%s}", sep, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11; sep=","}' "$TABLESPACES_OUT")"
DB_SIZE_METRICS="$(awk -F'|' '
  $1=="TABLESPACE" {
    total += $5
    max += $6
    growth += $7
    effective_free += $8
    used += ($5 - $4)
  }
  END {
    printf "%.2f|%.2f|%.2f|%.2f|%.2f", total+0, used+0, max+0, growth+0, effective_free+0
  }
' "$TABLESPACES_OUT")"
DATABASE_ALLOCATED_GB="$(printf '%s' "$DB_SIZE_METRICS" | awk -F'|' '{print $1}')"
DATABASE_USED_GB="$(printf '%s' "$DB_SIZE_METRICS" | awk -F'|' '{print $2}')"
DATABASE_MAX_GB="$(printf '%s' "$DB_SIZE_METRICS" | awk -F'|' '{print $3}')"
DATABASE_AUTOEXTEND_GROWTH_GB="$(printf '%s' "$DB_SIZE_METRICS" | awk -F'|' '{print $4}')"
DATABASE_EFFECTIVE_FREE_GB="$(printf '%s' "$DB_SIZE_METRICS" | awk -F'|' '{print $5}')"
ORACLE_MEMORY_LINE="$(awk -F'|' '$1=="ORACLE_MEMORY"{print $0; exit}' "$MEMORY_OUT")"
ORACLE_SGA_TARGET_MB="$(printf '%s' "$ORACLE_MEMORY_LINE" | awk -F'|' '{print int($2)}')"
ORACLE_SGA_MAX_SIZE_MB="$(printf '%s' "$ORACLE_MEMORY_LINE" | awk -F'|' '{print int($3)}')"
ORACLE_PGA_TARGET_MB="$(printf '%s' "$ORACLE_MEMORY_LINE" | awk -F'|' '{print int($4)}')"
ORACLE_MEMORY_TARGET_MB="$(printf '%s' "$ORACLE_MEMORY_LINE" | awk -F'|' '{print int($5)}')"
ORACLE_MEMORY_MAX_TARGET_MB="$(printf '%s' "$ORACLE_MEMORY_LINE" | awk -F'|' '{print int($6)}')"
[ -n "$ORACLE_SGA_TARGET_MB" ] || ORACLE_SGA_TARGET_MB=0
[ -n "$ORACLE_SGA_MAX_SIZE_MB" ] || ORACLE_SGA_MAX_SIZE_MB=0
[ -n "$ORACLE_PGA_TARGET_MB" ] || ORACLE_PGA_TARGET_MB=0
[ -n "$ORACLE_MEMORY_TARGET_MB" ] || ORACLE_MEMORY_TARGET_MB=0
[ -n "$ORACLE_MEMORY_MAX_TARGET_MB" ] || ORACLE_MEMORY_MAX_TARGET_MB=0
LOCKS_JSON="$(awk -F'|' '$1=="LOCK"{printf "%s{\"sid\":\"%s\",\"username\":\"%s\",\"blocking_sid\":\"%s\",\"wait_minutes\":%s,\"event\":\"%s\"}", sep, $2, $3, $4, $5, $6; sep=","}' "$LOCKS_OUT")"
DATAFILES_JSON="$(awk -F'|' '$1=="DATAFILE"{printf "%s{\"tablespace\":\"%s\",\"file_id\":%s,\"file_name\":\"%s\",\"size_gb\":%s,\"autoextensible\":\"%s\",\"max_gb\":%s}", sep, $2, $3, $4, $5, $6, $7; sep=","}' "$DATAFILES_OUT")"
FILESYSTEMS_OUT="$TMP_DIR/filesystems.out"
df -P | awk 'NR>1 {gsub("%","",$5); print "FILESYSTEM|" $1 "|" $2 "|" $3 "|" $4 "|" $5 "|" $6}' > "$FILESYSTEMS_OUT"
FILESYSTEMS_JSON="$(awk -F'|' '$1=="FILESYSTEM"{printf "%s{\"filesystem\":\"%s\",\"size_kb\":%s,\"used_kb\":%s,\"available_kb\":%s,\"used_pct\":%s,\"mount\":\"%s\"}", sep, $2, $3, $4, $5, $6, $7; sep=","}' "$FILESYSTEMS_OUT")"

cat > "$METRICS_JSON" <<EOF
{
  "run_id": "$RUN_ID",
  "collected_at": "$COLLECTED_AT",
  "client": "$CLIENTE",
  "environment": "$AMBIENTE",
  "hostname_expected": "$HOSTNAME_ALVO",
  "hostname_actual": "$SERVER_HOSTNAME",
  "oracle_sid": "$ORACLE_SID",
  "oracle_home": "$ORACLE_HOME",
  "oracle_version": "12.2.0.1.0",
  "os_info": "$(printf '%s' "$OS_INFO" | json_escape)",
  "os_cpu_count": $OS_CPU_COUNT,
  "os_cpu_model": "$(printf '%s' "$OS_CPU_MODEL" | json_escape)",
  "os_mem_total_mb": $OS_MEM_TOTAL_MB,
  "os_mem_used_mb": $OS_MEM_USED_MB,
  "os_mem_available_mb": $OS_MEM_AVAILABLE_MB,
  "oracle_sga_target_mb": $ORACLE_SGA_TARGET_MB,
  "oracle_sga_max_size_mb": $ORACLE_SGA_MAX_SIZE_MB,
  "oracle_pga_target_mb": $ORACLE_PGA_TARGET_MB,
  "oracle_memory_target_mb": $ORACLE_MEMORY_TARGET_MB,
  "oracle_memory_max_target_mb": $ORACLE_MEMORY_MAX_TARGET_MB,
  "database_allocated_gb": $DATABASE_ALLOCATED_GB,
  "database_used_gb": $DATABASE_USED_GB,
  "database_max_gb": $DATABASE_MAX_GB,
  "database_autoextend_growth_gb": $DATABASE_AUTOEXTEND_GROWTH_GB,
  "database_effective_free_gb": $DATABASE_EFFECTIVE_FREE_GB,
  "instance_status": "$INSTANCE_STATUS",
  "listener_status": "$LISTENER_STATUS",
  "rman_path": "$RMAN_PATH",
  "rman_age_hours": $RMAN_AGE,
  "rman_log_age_hours": $RMAN_LOG_AGE,
  "rman_file_age_hours": $RMAN_FILE_AGE,
  "rman_db_age_hours": $RMAN_DB_AGE,
  "rman_last_success_time": "$(printf '%s' "$RMAN_LAST_SUCCESS_TIME" | json_escape)",
  "rman_recent_bad_status_count": $RMAN_RECENT_BAD_STATUS_COUNT,
  "datapump_path": "$DATAPUMP_PATH",
  "datapump_dump_age_hours": $DATAPUMP_AGE,
  "datapump_log_dir": "$(printf '%s' "$DATAPUMP_LOG_DIR" | json_escape)",
  "datapump_log_path": "$(printf '%s' "$DATAPUMP_LOG_FILE" | json_escape)",
  "datapump_log_time": "$(printf '%s' "$DATAPUMP_LOG_TIME" | json_escape)",
  "datapump_log_age_hours": $DATAPUMP_LOG_AGE,
  "datapump_log_status": "$DATAPUMP_LOG_STATUS",
  "fra_enabled": false,
  "archive_path": "$(printf '%s' "$ARCHIVE_PATH_RESOLVED" | json_escape)",
  "alert_log_path": "$(printf '%s' "$ALERT_LOG_PATH" | json_escape)",
  "tablespaces": [$TABLESPACES_JSON],
  "datafiles": [$DATAFILES_JSON],
  "filesystems": [$FILESYSTEMS_JSON],
  "locks": [$LOCKS_JSON]
}
EOF

cat > "$RECOMMENDATIONS_JSON" <<EOF
{
  "run_id": "$RUN_ID",
  "mode": "$AI_MODE",
  "auto_execute": false,
  "message": "AI analysis not executed in MVP phase. Send findings.json to the AI analyzer in phase 2."
}
EOF

cat > "$ACTION_PLAN" <<EOF
# Oracle DBRE Action Plan

Run ID: $RUN_ID
Host: $SERVER_HOSTNAME
SID: $ORACLE_SID
Mode: $AI_MODE

This MVP does not execute corrective actions.
Review \`findings.json\` and approve any runbook before execution.
EOF

cp "$METRICS_JSON" "$LATEST_DIR/metrics.json"
cp "$FINDINGS_JSON" "$LATEST_DIR/findings.json"
cp "$RECOMMENDATIONS_JSON" "$LATEST_DIR/recommendations.json"
cp "$ACTION_PLAN" "$LATEST_DIR/action_plan.md"
cp "$RUN_LOG" "$LATEST_DIR/run.log"
cp "$TABLESPACES_OUT" "$LATEST_DIR/tablespaces.out"
cp "$TOPSQL_OUT" "$LATEST_DIR/top_sql.out"
cp "$INDEX_CANDIDATES_OUT" "$LATEST_DIR/index_candidates.out"
cp "$INDEX_RECOMMENDATIONS_OUT" "$LATEST_DIR/index_recommendations.out"
cp "$QUERY_RECOMMENDATIONS_OUT" "$LATEST_DIR/query_recommendations.out"
cp "$PROFILES_OUT" "$LATEST_DIR/profiles.out"
cp "$RMAN_OUT" "$LATEST_DIR/rman_status.out"
cp "$HEALTH_OUT" "$LATEST_DIR/health.out"
cp "$DATAFILES_OUT" "$LATEST_DIR/datafiles.out"
cp "$MEMORY_OUT" "$LATEST_DIR/memory.out"
cp "$DATABASE_OVERVIEW_OUT" "$LATEST_DIR/database_overview.out"
cp "$TOP_TABLES_OUT" "$LATEST_DIR/top_tables.out"
cp "$TABLESPACE_FRAGMENTATION_OUT" "$LATEST_DIR/tablespace_fragmentation.out"
cp "$PERFORMANCE_LIGHT_OUT" "$LATEST_DIR/performance_light.out"
cp "$STATS_HEALTH_OUT" "$LATEST_DIR/stats_health.out"
cp "$SEGMENT_GROWTH_OUT" "$LATEST_DIR/segment_growth.out"
cp "$FILESYSTEMS_OUT" "$LATEST_DIR/filesystems.out"
cp "$ALERT_OUT" "$LATEST_DIR/alert_errors.out"

log "Collection finished"
log "Output: $OUTPUT_DIR"

if [ "$MAIL_MODE" = "sendmail" ] && [ -x "$SENDMAIL" ]; then
  SUBJECT="Oracle DBRE $AMBIENTE $HOSTNAME_ALVO $ORACLE_SID - findings: $FINDING_COUNT"
  {
    echo "To: $EMAIL_ALERTA"
    echo "Subject: $SUBJECT"
    echo "Content-Type: text/plain; charset=UTF-8"
    echo
    echo "Oracle DBRE collection finished."
    echo
    echo "Host: $HOSTNAME_ALVO"
    echo "SID: $ORACLE_SID"
    echo "Run ID: $RUN_ID"
    echo "Findings: $FINDING_COUNT"
    echo "Output: $OUTPUT_DIR"
    echo
    cat "$FINDINGS_JSON"
  } | "$SENDMAIL" -t
fi

exit 0
