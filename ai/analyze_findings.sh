#!/bin/bash

set -u

ROOT_DIR="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
CONFIG_FILE="${2:-$ROOT_DIR/config/MLGLNXPORA01.env}"
LATEST_DIR="$ROOT_DIR/output/latest"
FINDINGS_JSON="$LATEST_DIR/findings.json"
METRICS_JSON="$LATEST_DIR/metrics.json"
RECOMMENDATIONS_JSON="$LATEST_DIR/recommendations.json"
ACTION_PLAN="$LATEST_DIR/action_plan.md"
ACTION_PLAN_HTML="$LATEST_DIR/action_plan.html"
CLIENT_REPORT_HTML="$LATEST_DIR/client_report.html"
HEALTH_SCORE_JSON="$LATEST_DIR/health_score.json"
HISTORY_DIR="$ROOT_DIR/analytics/history"
RAG_CONTEXT_JSON="$LATEST_DIR/rag_context.json"
RAG_CONTEXT_MD="$LATEST_DIR/rag_context.md"
RAG_CONTEXT_OUT="$LATEST_DIR/rag_context.out"
SUGGESTED_SQL="$LATEST_DIR/suggested_commands.sql"
EVIDENCE_PACKAGE="$LATEST_DIR/dbre_evidence_${RUN_ID:-latest}.tgz"
DASHBOARD_HTML="$ROOT_DIR/output/dashboard.html"

if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
fi

EMAIL_ALERTA="${EMAIL_ALERTA:-dba@slax.com.br}"
EMAIL_FROM="${EMAIL_FROM:-$EMAIL_ALERTA}"
EMAIL_ANALISTA="${EMAIL_ANALISTA:-$EMAIL_ALERTA}"
CLIENT_LOGO_URL="${CLIENT_LOGO_URL:-}"
SIGNATURE_LOGO_URL="${SIGNATURE_LOGO_URL:-}"
MAIL_MODE="${MAIL_MODE:-sendmail}"
SENDMAIL="${SENDMAIL:-/usr/sbin/sendmail}"
SENDEMAIL_PL="${SENDEMAIL_PL:-/home/oracle/sendEmail-v1.56/sendEmail.pl}"
SMTP_SERVER="${SMTP_SERVER:-smtp.hostinger.com:587}"
SMTP_USER="${SMTP_USER:-$EMAIL_FROM}"
SMTP_PASS="${SMTP_PASS:-}"
SMTP_TLS="${SMTP_TLS:-yes}"
SEND_ACTION_PLAN_EMAIL="${SEND_ACTION_PLAN_EMAIL:-true}"
SEND_ANALYST_SQL_EMAIL="${SEND_ANALYST_SQL_EMAIL:-true}"
RAG_ENABLED="${RAG_ENABLED:-false}"
PYTHON3="${PYTHON3:-python3}"

if [ ! -f "$FINDINGS_JSON" ]; then
  echo "findings.json not found: $FINDINGS_JSON" >&2
  exit 1
fi

mkdir -p "$LATEST_DIR"
mkdir -p "$HISTORY_DIR"

get_metric() {
  KEY="$1"
  sed -n "s/.*\"$KEY\": \"\\([^\"]*\\)\".*/\\1/p" "$METRICS_JSON" 2>/dev/null | head -1
}

get_metric_number() {
  KEY="$1"
  sed -n "s/.*\"$KEY\": \\([0-9][0-9.]*\\).*/\\1/p" "$METRICS_JSON" 2>/dev/null | head -1
}

RUN_ID="$(get_metric run_id)"
CLIENT="$(get_metric client)"
ENVIRONMENT="$(get_metric environment)"
HOST="$(get_metric hostname_actual)"
SID="$(get_metric oracle_sid)"
OS_INFO_HTML="$(get_metric os_info)"
OS_CPU_COUNT_HTML="$(get_metric_number os_cpu_count)"
OS_CPU_MODEL_HTML="$(get_metric os_cpu_model)"
OS_MEM_TOTAL_MB_HTML="$(get_metric_number os_mem_total_mb)"
OS_MEM_USED_MB_HTML="$(get_metric_number os_mem_used_mb)"
OS_MEM_AVAILABLE_MB_HTML="$(get_metric_number os_mem_available_mb)"
ORACLE_SGA_TARGET_MB_HTML="$(get_metric_number oracle_sga_target_mb)"
ORACLE_SGA_MAX_SIZE_MB_HTML="$(get_metric_number oracle_sga_max_size_mb)"
ORACLE_PGA_TARGET_MB_HTML="$(get_metric_number oracle_pga_target_mb)"
ORACLE_MEMORY_TARGET_MB_HTML="$(get_metric_number oracle_memory_target_mb)"
ORACLE_MEMORY_MAX_TARGET_MB_HTML="$(get_metric_number oracle_memory_max_target_mb)"
RMAN_LAST_SUCCESS_TIME_HTML="$(get_metric rman_last_success_time)"
RMAN_RECENT_BAD_STATUS_COUNT_HTML="$(get_metric_number rman_recent_bad_status_count)"
RMAN_DB_AGE_HTML="$(get_metric_number rman_db_age_hours)"
DATAPUMP_LOG_STATUS_HTML="$(get_metric datapump_log_status)"
DATAPUMP_LOG_PATH_HTML="$(get_metric datapump_log_path)"
DATAPUMP_LOG_TIME_HTML="$(get_metric datapump_log_time)"
DATAPUMP_DUMP_AGE_HTML="$(get_metric_number datapump_dump_age_hours)"
DATAPUMP_LOG_AGE_HTML="$(get_metric_number datapump_log_age_hours)"
DATABASE_ALLOCATED_GB="$(get_metric_number database_allocated_gb)"
DATABASE_USED_GB="$(get_metric_number database_used_gb)"
DATABASE_MAX_GB="$(get_metric_number database_max_gb)"
DATABASE_AUTOEXTEND_GROWTH_GB="$(get_metric_number database_autoextend_growth_gb)"
DATABASE_EFFECTIVE_FREE_GB="$(get_metric_number database_effective_free_gb)"

[ -n "$RUN_ID" ] || RUN_ID="unknown"
[ -n "$CLIENT" ] || CLIENT="unknown"
[ -n "$ENVIRONMENT" ] || ENVIRONMENT="unknown"
[ -n "$HOST" ] || HOST="unknown"
[ -n "$SID" ] || SID="unknown"
[ -n "$OS_INFO_HTML" ] || OS_INFO_HTML="N/A"
[ -n "$OS_CPU_COUNT_HTML" ] || OS_CPU_COUNT_HTML="0"
[ -n "$OS_CPU_MODEL_HTML" ] || OS_CPU_MODEL_HTML="N/A"
[ -n "$OS_MEM_TOTAL_MB_HTML" ] || OS_MEM_TOTAL_MB_HTML="0"
[ -n "$OS_MEM_USED_MB_HTML" ] || OS_MEM_USED_MB_HTML="0"
[ -n "$OS_MEM_AVAILABLE_MB_HTML" ] || OS_MEM_AVAILABLE_MB_HTML="0"
[ -n "$ORACLE_SGA_TARGET_MB_HTML" ] || ORACLE_SGA_TARGET_MB_HTML="0"
[ -n "$ORACLE_SGA_MAX_SIZE_MB_HTML" ] || ORACLE_SGA_MAX_SIZE_MB_HTML="0"
[ -n "$ORACLE_PGA_TARGET_MB_HTML" ] || ORACLE_PGA_TARGET_MB_HTML="0"
[ -n "$ORACLE_MEMORY_TARGET_MB_HTML" ] || ORACLE_MEMORY_TARGET_MB_HTML="0"
[ -n "$ORACLE_MEMORY_MAX_TARGET_MB_HTML" ] || ORACLE_MEMORY_MAX_TARGET_MB_HTML="0"
EVIDENCE_PACKAGE="$LATEST_DIR/dbre_evidence_${RUN_ID}.tgz"
[ -n "$RMAN_LAST_SUCCESS_TIME_HTML" ] || RMAN_LAST_SUCCESS_TIME_HTML="N/A"
[ -n "$RMAN_RECENT_BAD_STATUS_COUNT_HTML" ] || RMAN_RECENT_BAD_STATUS_COUNT_HTML="0"
[ -n "$RMAN_DB_AGE_HTML" ] || RMAN_DB_AGE_HTML="999999"
[ -n "$DATAPUMP_LOG_STATUS_HTML" ] || DATAPUMP_LOG_STATUS_HTML="N/A"
[ -n "$DATAPUMP_LOG_PATH_HTML" ] || DATAPUMP_LOG_PATH_HTML="N/A"
[ -n "$DATAPUMP_LOG_TIME_HTML" ] || DATAPUMP_LOG_TIME_HTML="N/A"
[ -n "$DATAPUMP_DUMP_AGE_HTML" ] || DATAPUMP_DUMP_AGE_HTML="999999"
[ -n "$DATAPUMP_LOG_AGE_HTML" ] || DATAPUMP_LOG_AGE_HTML="999999"
[ -n "$DATABASE_ALLOCATED_GB" ] || DATABASE_ALLOCATED_GB="0"
[ -n "$DATABASE_USED_GB" ] || DATABASE_USED_GB="0"
[ -n "$DATABASE_MAX_GB" ] || DATABASE_MAX_GB="0"
[ -n "$DATABASE_AUTOEXTEND_GROWTH_GB" ] || DATABASE_AUTOEXTEND_GROWTH_GB="0"
[ -n "$DATABASE_EFFECTIVE_FREE_GB" ] || DATABASE_EFFECTIVE_FREE_GB="0"

TMP_ITEMS="$LATEST_DIR/.action_items.tmp"
awk '
  /"check":/ { check=$0; gsub(/^.*"check": "/,"",check); gsub(/".*$/,"",check) }
  /"severity":/ { severity=$0; gsub(/^.*"severity": "/,"",severity); gsub(/".*$/,"",severity) }
  /"message":/ { message=$0; gsub(/^.*"message": "/,"",message); gsub(/".*$/,"",message) }
  /"recommended_runbook":/ {
    runbook=$0; gsub(/^.*"recommended_runbook": "/,"",runbook); gsub(/".*$/,"",runbook)
    printf "%s|%s|%s|%s\n", severity, check, runbook, message
  }
' "$FINDINGS_JSON" > "$TMP_ITEMS"

COUNT="$(wc -l < "$TMP_ITEMS" | tr -d ' ')"
CRITICAL_COUNT="$(awk -F'|' '$1=="critical"{c++} END{print c+0}' "$TMP_ITEMS")"
WARNING_COUNT="$(awk -F'|' '$1=="warning"{c++} END{print c+0}' "$TMP_ITEMS")"
INFO_COUNT="$(awk -F'|' '$1=="info"{c++} END{print c+0}' "$TMP_ITEMS")"

count_check_severity() {
  CHECK_NAME="$1"
  SEV_NAME="$2"
  awk -F'|' -v check="$CHECK_NAME" -v sev="$SEV_NAME" '$2==check && $1==sev {c++} END{print c+0}' "$TMP_ITEMS"
}

count_check() {
  CHECK_NAME="$1"
  awk -F'|' -v check="$CHECK_NAME" '$2==check {c++} END{print c+0}' "$TMP_ITEMS"
}

clamp_score() {
  SCORE="$1"
  if [ "$SCORE" -lt 0 ]; then echo 0; elif [ "$SCORE" -gt 100 ]; then echo 100; else echo "$SCORE"; fi
}

INSTANCE_CRIT="$(count_check_severity instance_status critical)"
LISTENER_WARN="$(count_check listener_status)"
TABLESPACE_CRIT="$(count_check_severity tablespace_usage critical)"
TABLESPACE_WARN="$(count_check_severity tablespace_usage warning)"
FS_CRIT="$(count_check_severity filesystem_free critical)"
FS_WARN="$(count_check_severity filesystem_free warning)"
RMAN_CRIT="$(count_check_severity rman_backup_age critical)"
RMAN_PATH_CRIT="$(count_check_severity rman_path critical)"
RMAN_BAD_STATUS_CRIT="$(count_check_severity rman_bad_status critical)"
DATAPUMP_WARN="$(count_check datapump_age)"
DATAPUMP_STATUS_WARN="$(count_check datapump_failed_status)"
DATAPUMP_UNKNOWN_WARN="$(count_check datapump_unknown_status)"
DATAPUMP_LOG_MISSING_WARN="$(count_check datapump_log_missing)"
PROFILE_WARN="$(count_check profile_security)"
JOB_WARN="$(count_check oracle_job_failed)"
LOCK_WARN="$(count_check blocking_session)"
ALERT_CRIT="$(count_check_severity alert_log_errors critical)"
ALERT_WARN="$(count_check_severity alert_log_errors warning)"
INDEX_INFO="$(count_check index_candidates)"

AVAILABILITY_SCORE="$(clamp_score $((100 - INSTANCE_CRIT*70 - LISTENER_WARN*30)))"
CAPACITY_SCORE="$(clamp_score $((100 - TABLESPACE_CRIT*18 - TABLESPACE_WARN*8 - FS_CRIT*30 - FS_WARN*12)))"
BACKUP_SCORE="$(clamp_score $((100 - RMAN_CRIT*55 - RMAN_PATH_CRIT*60 - RMAN_BAD_STATUS_CRIT*45 - DATAPUMP_WARN*15 - DATAPUMP_STATUS_WARN*25 - DATAPUMP_UNKNOWN_WARN*12 - DATAPUMP_LOG_MISSING_WARN*12)))"
SECURITY_SCORE="$(clamp_score $((100 - PROFILE_WARN*4)))"
OPERATIONS_SCORE="$(clamp_score $((100 - JOB_WARN*12 - LOCK_WARN*15 - ALERT_CRIT*40 - ALERT_WARN*15)))"
PERFORMANCE_SCORE="$(clamp_score $((100 - INDEX_INFO*10)))"
OVERALL_SCORE="$(( (AVAILABILITY_SCORE + CAPACITY_SCORE + BACKUP_SCORE + SECURITY_SCORE + OPERATIONS_SCORE + PERFORMANCE_SCORE) / 6 ))"
WEIGHTED_SCORE="$(( (AVAILABILITY_SCORE*25 + BACKUP_SCORE*25 + CAPACITY_SCORE*20 + PERFORMANCE_SCORE*20 + SECURITY_SCORE*10) / 100 ))"

SCORE_CLASS="ok"
SCORE_COLOR="#16803c"
SCORE_BG="#e8f7ee"
SCORE_LABEL="SAUDAVEL"
if [ "$OVERALL_SCORE" -lt 70 ]; then
  SCORE_CLASS="critical"
  SCORE_COLOR="#b42318"
  SCORE_BG="#fde8e7"
  SCORE_LABEL="CRITICO"
elif [ "$OVERALL_SCORE" -lt 85 ]; then
  SCORE_CLASS="warning"
  SCORE_COLOR="#b7791f"
  SCORE_BG="#fff4db"
  SCORE_LABEL="ATENCAO"
fi
WEIGHTED_SCORE_CLASS="ok"
WEIGHTED_SCORE_LABEL="BAIXO RISCO"
if [ "$WEIGHTED_SCORE" -lt 70 ]; then
  WEIGHTED_SCORE_CLASS="critical"
  WEIGHTED_SCORE_LABEL="RISCO ALTO"
elif [ "$WEIGHTED_SCORE" -lt 85 ]; then
  WEIGHTED_SCORE_CLASS="warning"
  WEIGHTED_SCORE_LABEL="ATENCAO"
fi

area_status() {
  CRIT="$1"
  WARN="$2"
  if [ "$CRIT" -gt 0 ]; then
    echo "CRITICO|critical"
  elif [ "$WARN" -gt 0 ]; then
    echo "ATENCAO|warning"
  else
    echo "OK|ok"
  fi
}

DB_STATUS="$(area_status "$INSTANCE_CRIT" 0)"
DB_LABEL="${DB_STATUS%%|*}"
DB_CLASS="${DB_STATUS##*|}"
LISTENER_STATUS_CARD="$(area_status 0 "$LISTENER_WARN")"
LISTENER_LABEL="${LISTENER_STATUS_CARD%%|*}"
LISTENER_CLASS="${LISTENER_STATUS_CARD##*|}"
RMAN_STATUS_CARD="$(area_status "$((RMAN_CRIT + RMAN_PATH_CRIT + RMAN_BAD_STATUS_CRIT))" 0)"
RMAN_LABEL="${RMAN_STATUS_CARD%%|*}"
RMAN_CLASS="${RMAN_STATUS_CARD##*|}"
DATAPUMP_STATUS_CARD="$(area_status 0 "$((DATAPUMP_WARN + DATAPUMP_STATUS_WARN + DATAPUMP_UNKNOWN_WARN + DATAPUMP_LOG_MISSING_WARN))")"
DATAPUMP_LABEL="${DATAPUMP_STATUS_CARD%%|*}"
DATAPUMP_CLASS="${DATAPUMP_STATUS_CARD##*|}"
CAPACITY_STATUS_CARD="$(area_status "$((TABLESPACE_CRIT + FS_CRIT))" "$((TABLESPACE_WARN + FS_WARN))")"
CAPACITY_LABEL="${CAPACITY_STATUS_CARD%%|*}"
CAPACITY_CLASS="${CAPACITY_STATUS_CARD##*|}"
PERFORMANCE_STATUS_CARD="$(area_status 0 "$INDEX_INFO")"
PERFORMANCE_LABEL="${PERFORMANCE_STATUS_CARD%%|*}"
PERFORMANCE_CLASS="${PERFORMANCE_STATUS_CARD##*|}"
SECURITY_STATUS_CARD="$(area_status 0 "$PROFILE_WARN")"
SECURITY_LABEL="${SECURITY_STATUS_CARD%%|*}"
SECURITY_CLASS="${SECURITY_STATUS_CARD##*|}"
JOBS_STATUS_CARD="$(area_status 0 "$JOB_WARN")"
JOBS_LABEL="${JOBS_STATUS_CARD%%|*}"
JOBS_CLASS="${JOBS_STATUS_CARD##*|}"

EXEC_SUMMARY_STATUS="Ambiente saudavel, sem acao corretiva imediata detectada."
if [ "$CRITICAL_COUNT" -gt 0 ]; then
  EXEC_SUMMARY_STATUS="$CRITICAL_COUNT finding(s) critico(s) exigem revisao prioritaria."
elif [ "$WARNING_COUNT" -gt 0 ]; then
  EXEC_SUMMARY_STATUS="$WARNING_COUNT finding(s) de atencao exigem acompanhamento DBA."
elif [ "$INFO_COUNT" -gt 0 ]; then
  EXEC_SUMMARY_STATUS="$INFO_COUNT oportunidade(s) de melhoria foram identificadas."
fi

HISTORY_FILE="$HISTORY_DIR/${HOST}_${SID}_daily.csv"
PREVIOUS_SCORE=""
PREVIOUS_AVAILABILITY=""
PREVIOUS_CAPACITY=""
PREVIOUS_BACKUP=""
PREVIOUS_PERFORMANCE=""
PREVIOUS_SECURITY=""
PREVIOUS_OPERATIONS=""
PREVIOUS_CRITICAL=""
PREVIOUS_WARNING=""
PREVIOUS_INFO=""
if [ -f "$HISTORY_FILE" ]; then
  PREVIOUS_LINE="$(tail -1 "$HISTORY_FILE")"
  PREVIOUS_SCORE="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $4}')"
  PREVIOUS_AVAILABILITY="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $5}')"
  PREVIOUS_CAPACITY="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $6}')"
  PREVIOUS_BACKUP="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $7}')"
  PREVIOUS_PERFORMANCE="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $8}')"
  PREVIOUS_SECURITY="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $9}')"
  PREVIOUS_OPERATIONS="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $10}')"
  PREVIOUS_CRITICAL="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $11}')"
  PREVIOUS_WARNING="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $12}')"
  PREVIOUS_INFO="$(printf '%s\n' "$PREVIOUS_LINE" | awk -F',' '{print $13}')"
fi
TREND_TEXT="baseline"
TREND_DELTA="0"
if [ -n "$PREVIOUS_SCORE" ]; then
  TREND_DELTA="$((OVERALL_SCORE - PREVIOUS_SCORE))"
  if [ "$TREND_DELTA" -gt 0 ]; then
    TREND_TEXT="improved +$TREND_DELTA"
  elif [ "$TREND_DELTA" -lt 0 ]; then
    TREND_TEXT="worsened $TREND_DELTA"
  else
    TREND_TEXT="stable"
  fi
fi

delta_or_base() {
  CURRENT="$1"
  PREVIOUS="$2"
  if [ -n "$PREVIOUS" ]; then
    DELTA=$((CURRENT - PREVIOUS))
    if [ "$DELTA" -gt 0 ]; then
      echo "+$DELTA"
    else
      echo "$DELTA"
    fi
  else
    echo "baseline"
  fi
}

AVAILABILITY_DELTA="$(delta_or_base "$AVAILABILITY_SCORE" "$PREVIOUS_AVAILABILITY")"
CAPACITY_DELTA="$(delta_or_base "$CAPACITY_SCORE" "$PREVIOUS_CAPACITY")"
BACKUP_DELTA="$(delta_or_base "$BACKUP_SCORE" "$PREVIOUS_BACKUP")"
PERFORMANCE_DELTA="$(delta_or_base "$PERFORMANCE_SCORE" "$PREVIOUS_PERFORMANCE")"
SECURITY_DELTA="$(delta_or_base "$SECURITY_SCORE" "$PREVIOUS_SECURITY")"
OPERATIONS_DELTA="$(delta_or_base "$OPERATIONS_SCORE" "$PREVIOUS_OPERATIONS")"
CRITICAL_DELTA="$(delta_or_base "$CRITICAL_COUNT" "$PREVIOUS_CRITICAL")"
WARNING_DELTA="$(delta_or_base "$WARNING_COUNT" "$PREVIOUS_WARNING")"
INFO_DELTA="$(delta_or_base "$INFO_COUNT" "$PREVIOUS_INFO")"

cat > "$HEALTH_SCORE_JSON" <<EOF
{
  "run_id": "$RUN_ID",
  "client": "$CLIENT",
  "environment": "$ENVIRONMENT",
  "host": "$HOST",
  "sid": "$SID",
  "overall_score": $OVERALL_SCORE,
  "weighted_score": $WEIGHTED_SCORE,
  "weighted_score_label": "$WEIGHTED_SCORE_LABEL",
  "score_class": "$SCORE_CLASS",
  "trend": "$TREND_TEXT",
  "trend_delta": $TREND_DELTA,
  "domains": {
    "availability": $AVAILABILITY_SCORE,
    "capacity": $CAPACITY_SCORE,
    "backup_recovery": $BACKUP_SCORE,
    "performance": $PERFORMANCE_SCORE,
    "security": $SECURITY_SCORE,
    "operations": $OPERATIONS_SCORE
  }
}
EOF

if [ ! -f "$HISTORY_FILE" ]; then
  echo "collected_at,host,sid,overall,availability,capacity,backup_recovery,performance,security,operations,critical,warning,info" > "$HISTORY_FILE"
fi
echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ'),$HOST,$SID,$OVERALL_SCORE,$AVAILABILITY_SCORE,$CAPACITY_SCORE,$BACKUP_SCORE,$PERFORMANCE_SCORE,$SECURITY_SCORE,$OPERATIONS_SCORE,$CRITICAL_COUNT,$WARNING_COUNT,$INFO_COUNT" >> "$HISTORY_FILE"

DB_SIZE_HISTORY_FILE="$HISTORY_DIR/${HOST}_${SID}_db_size_daily.csv"
if [ ! -f "$DB_SIZE_HISTORY_FILE" ]; then
  echo "collected_at,host,sid,allocated_gb,used_gb,max_gb,effective_free_gb" > "$DB_SIZE_HISTORY_FILE"
fi
echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ'),$HOST,$SID,$DATABASE_ALLOCATED_GB,$DATABASE_USED_GB,$DATABASE_MAX_GB,$DATABASE_EFFECTIVE_FREE_GB" >> "$DB_SIZE_HISTORY_FILE"

FINDING_HISTORY_FILE="$HISTORY_DIR/${HOST}_${SID}_finding_history.psv"
CURRENT_FINDINGS_TMP="$LATEST_DIR/.current_findings.tmp"
RECURRENCE_TMP="$LATEST_DIR/.recurrence.tmp"
if [ ! -f "$FINDING_HISTORY_FILE" ]; then
  echo "collected_at|host|sid|severity|check|runbook|message_key|message" > "$FINDING_HISTORY_FILE"
fi
: > "$CURRENT_FINDINGS_TMP"
: > "$RECURRENCE_TMP"
while IFS='|' read -r SEVERITY CHECK RUNBOOK MESSAGE; do
  [ -n "$CHECK" ] || continue
  MESSAGE_KEY="$(printf '%s' "$MESSAGE" | cksum | awk '{print $1}')"
  HIST_COUNT="$(awk -F'|' -v sev="$SEVERITY" -v chk="$CHECK" -v rb="$RUNBOOK" -v key="$MESSAGE_KEY" 'NR>1 && $4==sev && $5==chk && $6==rb && $7==key {c++} END{print c+0}' "$FINDING_HISTORY_FILE")"
  if [ "$HIST_COUNT" -eq 0 ]; then
    RECURRENCE_STATUS="NOVO"
  elif [ "$HIST_COUNT" -ge 3 ]; then
    RECURRENCE_STATUS="RECORRENTE"
  else
    RECURRENCE_STATUS="EM_OBSERVACAO"
  fi
  printf '%s|%s|%s|%s|%s|%s\n' "$RECURRENCE_STATUS" "$HIST_COUNT" "$SEVERITY" "$CHECK" "$RUNBOOK" "$MESSAGE" >> "$RECURRENCE_TMP"
  printf '%s|%s|%s|%s|%s|%s|%s|%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$HOST" "$SID" "$SEVERITY" "$CHECK" "$RUNBOOK" "$MESSAGE_KEY" "$MESSAGE" >> "$CURRENT_FINDINGS_TMP"
done < "$TMP_ITEMS"
cat "$CURRENT_FINDINGS_TMP" >> "$FINDING_HISTORY_FILE"

DB_SIZE_FORECAST="$(awk -F',' -v current_alloc="$DATABASE_ALLOCATED_GB" -v current_used="$DATABASE_USED_GB" -v max="$DATABASE_MAX_GB" '
  NR>1 && $4+0 > 0 && $5+0 > 0 {
    day=substr($1,1,10)
    daily_used[day]=$5+0
    daily_alloc[day]=$4+0
    daily_date[day]=$1
  }
  END {
    for (day in daily_used) {
      days_seen++
      if (first_day == "" || day < first_day) first_day=day
      if (last_day == "" || day > last_day) last_day=day
    }
    if (days_seen < 31) {
      printf "0.00|0.00|BASELINE|Historico insuficiente: aguardando pelo menos 31 dias validos para projetar crescimento com confianca."
      exit
    }
    cmd="date -d \"" first_day "\" +%s"
    cmd | getline first_epoch
    close(cmd)
    cmd="date -d \"" last_day "\" +%s"
    cmd | getline last_epoch
    close(cmd)
    span_days=(last_epoch-first_epoch)/86400
    first_used=daily_used[first_day]
    last_used=daily_used[last_day]
    if (span_days < 30 || last_used < first_used) {
      printf "0.00|0.00|BASELINE|Historico ainda insuficiente para tendencia confiavel: necessario intervalo minimo de 31 dias corridos."
      exit
    }
    growth_per_day=(last_used-first_used)/span_days
    if (growth_per_day < 0.01) {
      printf "0.00|%.2f|ESTAVEL|Crescimento medio ainda nao relevante no historico valido.", current_used
      exit
    }
    forecast=current_used+(growth_per_day*365)
    status="PROJETADO"
    note="Projecao baseada no crescimento do espaco usado, com amostras diarias validas e intervalo minimo de 31 dias."
    if (max > 0 && forecast > max) {
      forecast=max
      status="LIMITADO"
      note="Projecao do uso limitada pelo maxsize/autoextend configurado."
    }
    printf "%.2f|%.2f|%s|%s", growth_per_day, forecast, status, note
  }
' "$DB_SIZE_HISTORY_FILE")"
DATABASE_GROWTH_PER_DAY_GB="$(printf '%s' "$DB_SIZE_FORECAST" | awk -F'|' '{print $1}')"
DATABASE_FORECAST_12M_GB="$(printf '%s' "$DB_SIZE_FORECAST" | awk -F'|' '{print $2}')"
DATABASE_FORECAST_STATUS="$(printf '%s' "$DB_SIZE_FORECAST" | awk -F'|' '{print $3}')"
DATABASE_FORECAST_NOTE="$(printf '%s' "$DB_SIZE_FORECAST" | awk -F'|' '{print $4}')"
DATABASE_FORECAST_12M_LABEL="${DATABASE_FORECAST_12M_GB} GB"
DATABASE_GROWTH_PER_DAY_LABEL="${DATABASE_GROWTH_PER_DAY_GB} GB/dia"
if [ "$DATABASE_FORECAST_STATUS" = "BASELINE" ]; then
  DATABASE_FORECAST_12M_LABEL="Aguardando"
  DATABASE_GROWTH_PER_DAY_LABEL="Aguardando"
fi

QUERY_IMPROVEMENT_COUNT="0"
if [ -f "$LATEST_DIR/query_recommendations.out" ]; then
  QUERY_IMPROVEMENT_COUNT="$(awk -F'|' '$1=="QUERY_REC"{ if (!seen[$2 "|" $4]++) count++ } END{print count+0}' "$LATEST_DIR/query_recommendations.out")"
fi
INDEX_CANDIDATE_COUNT="0"
if [ -f "$LATEST_DIR/index_candidates.out" ]; then
  INDEX_CANDIDATE_COUNT="$(awk -F'|' '$1=="INDEX_CANDIDATE"{count++} END{print count+0}' "$LATEST_DIR/index_candidates.out")"
fi
INDEX_RECOMMENDATION_COUNT="0"
INDEX_RECOMMENDATION_EXECS="0"
INDEX_RECOMMENDATION_BUFFERS="0"
if [ -f "$LATEST_DIR/index_recommendations.out" ]; then
  INDEX_RECOMMENDATION_COUNT="$(awk -F'|' '$1=="INDEX_RECOMMENDATION"{count++} END{print count+0}' "$LATEST_DIR/index_recommendations.out")"
  INDEX_RECOMMENDATION_EXECS="$(awk -F'|' '$1=="INDEX_RECOMMENDATION"{sum+=$6} END{printf "%.0f", sum+0}' "$LATEST_DIR/index_recommendations.out")"
  INDEX_RECOMMENDATION_BUFFERS="$(awk -F'|' '$1=="INDEX_RECOMMENDATION"{sum+=$7} END{printf "%.0f", sum+0}' "$LATEST_DIR/index_recommendations.out")"
fi
QUERY_IMPROVEMENT_SQLS="$QUERY_IMPROVEMENT_COUNT"
POTENTIAL_GAIN_LOW="0"
POTENTIAL_GAIN_HIGH="0"
if [ "$QUERY_IMPROVEMENT_COUNT" -gt 0 ] || [ "$INDEX_RECOMMENDATION_COUNT" -gt 0 ]; then
  POTENTIAL_GAIN_LOW="20"
  POTENTIAL_GAIN_HIGH="40"
fi
PROFILE_RISK_COUNT_HTML="0"
if [ -f "$LATEST_DIR/profiles.out" ]; then
  PROFILE_RISK_COUNT_HTML="$(awk -F'|' '$1=="PROFILE_RISK"{count++} END{print count+0}' "$LATEST_DIR/profiles.out")"
fi

IMPROVEMENT_HISTORY_FILE="$HISTORY_DIR/${HOST}_${SID}_improvement_history.csv"
PREVIOUS_IMPROVEMENT_LINE=""
PREVIOUS_QUERY_IMPROVEMENTS=""
PREVIOUS_INDEX_RECOMMENDATIONS=""
PREVIOUS_INDEX_CANDIDATES=""
PREVIOUS_PROFILE_RISKS=""
PREVIOUS_IMPROVEMENT_CRITICAL=""
PREVIOUS_IMPROVEMENT_WARNING=""
PREVIOUS_IMPROVEMENT_SCORE=""
PREVIOUS_IMPROVEMENT_PERFORMANCE=""
PREVIOUS_INDEX_EXECS=""
PREVIOUS_INDEX_BUFFERS=""
if [ -f "$IMPROVEMENT_HISTORY_FILE" ]; then
  PREVIOUS_IMPROVEMENT_LINE="$(tail -1 "$IMPROVEMENT_HISTORY_FILE")"
  PREVIOUS_QUERY_IMPROVEMENTS="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $4}')"
  PREVIOUS_INDEX_RECOMMENDATIONS="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $5}')"
  PREVIOUS_INDEX_CANDIDATES="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $6}')"
  PREVIOUS_PROFILE_RISKS="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $7}')"
  PREVIOUS_IMPROVEMENT_CRITICAL="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $8}')"
  PREVIOUS_IMPROVEMENT_WARNING="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $9}')"
  PREVIOUS_IMPROVEMENT_SCORE="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $10}')"
  PREVIOUS_IMPROVEMENT_PERFORMANCE="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $11}')"
  PREVIOUS_INDEX_EXECS="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $12}')"
  PREVIOUS_INDEX_BUFFERS="$(printf '%s\n' "$PREVIOUS_IMPROVEMENT_LINE" | awk -F',' '{print $13}')"
fi

pending_delta_text() {
  CURRENT="$1"
  PREVIOUS="$2"
  UNIT="$3"
  if [ -z "$PREVIOUS" ]; then
    echo "baseline"
    return
  fi
  DIFF=$((PREVIOUS - CURRENT))
  if [ "$DIFF" -gt 0 ]; then
    echo "melhorou $DIFF $UNIT"
  elif [ "$DIFF" -lt 0 ]; then
    echo "aumentou $((-DIFF)) $UNIT"
  else
    echo "sem mudanca"
  fi
}

score_delta_text() {
  CURRENT="$1"
  PREVIOUS="$2"
  UNIT="$3"
  if [ -z "$PREVIOUS" ]; then
    echo "baseline"
    return
  fi
  DIFF=$((CURRENT - PREVIOUS))
  if [ "$DIFF" -gt 0 ]; then
    echo "melhorou +$DIFF $UNIT"
  elif [ "$DIFF" -lt 0 ]; then
    echo "reduziu $DIFF $UNIT"
  else
    echo "sem mudanca"
  fi
}

QUERY_IMPROVEMENT_DELTA_TEXT="$(pending_delta_text "$QUERY_IMPROVEMENT_COUNT" "$PREVIOUS_QUERY_IMPROVEMENTS" "query(s)")"
INDEX_RECOMMENDATION_DELTA_TEXT="$(pending_delta_text "$INDEX_RECOMMENDATION_COUNT" "$PREVIOUS_INDEX_RECOMMENDATIONS" "indice(s)")"
INDEX_CANDIDATE_DELTA_TEXT="$(pending_delta_text "$INDEX_CANDIDATE_COUNT" "$PREVIOUS_INDEX_CANDIDATES" "revisao(oes)")"
PROFILE_RISK_DELTA_TEXT="$(pending_delta_text "$PROFILE_RISK_COUNT_HTML" "$PREVIOUS_PROFILE_RISKS" "risco(s)")"
CRITICAL_IMPROVEMENT_DELTA_TEXT="$(pending_delta_text "$CRITICAL_COUNT" "$PREVIOUS_IMPROVEMENT_CRITICAL" "critico(s)")"
WARNING_IMPROVEMENT_DELTA_TEXT="$(pending_delta_text "$WARNING_COUNT" "$PREVIOUS_IMPROVEMENT_WARNING" "alerta(s)")"
SCORE_IMPROVEMENT_DELTA_TEXT="$(score_delta_text "$OVERALL_SCORE" "$PREVIOUS_IMPROVEMENT_SCORE" "ponto(s)")"
PERFORMANCE_IMPROVEMENT_DELTA_TEXT="$(score_delta_text "$PERFORMANCE_SCORE" "$PREVIOUS_IMPROVEMENT_PERFORMANCE" "ponto(s)")"
INDEX_EXECS_DELTA_TEXT="$(pending_delta_text "$INDEX_RECOMMENDATION_EXECS" "$PREVIOUS_INDEX_EXECS" "execucao(oes)")"
INDEX_BUFFERS_DELTA_TEXT="$(pending_delta_text "$INDEX_RECOMMENDATION_BUFFERS" "$PREVIOUS_INDEX_BUFFERS" "buffer get(s)")"

if [ ! -f "$IMPROVEMENT_HISTORY_FILE" ]; then
  echo "collected_at,host,sid,query_improvements,index_recommendations,index_candidates,profile_risks,critical,warning,overall_score,performance_score,index_execs,index_buffers" > "$IMPROVEMENT_HISTORY_FILE"
fi
echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ'),$HOST,$SID,$QUERY_IMPROVEMENT_COUNT,$INDEX_RECOMMENDATION_COUNT,$INDEX_CANDIDATE_COUNT,$PROFILE_RISK_COUNT_HTML,$CRITICAL_COUNT,$WARNING_COUNT,$OVERALL_SCORE,$PERFORMANCE_SCORE,$INDEX_RECOMMENDATION_EXECS,$INDEX_RECOMMENDATION_BUFFERS" >> "$IMPROVEMENT_HISTORY_FILE"

PRIORITY_ACTIONS_TMP="$LATEST_DIR/.priority_actions.tmp"
: > "$PRIORITY_ACTIONS_TMP"
awk -F'|' '
  $1=="critical" {
    print "CRITICO|" $2 "|Atuar no runbook " $3 ": " $4
  }
  $1=="warning" {
    print "ATENCAO|" $2 "|Revisar runbook " $3 ": " $4
  }
' "$TMP_ITEMS" | head -5 > "$PRIORITY_ACTIONS_TMP"
if [ ! -s "$PRIORITY_ACTIONS_TMP" ]; then
  if [ "$INDEX_RECOMMENDATION_COUNT" -gt 0 ]; then
    echo "MELHORIA|indices|Validar/rejeitar $INDEX_RECOMMENDATION_COUNT CREATE INDEX sugerido(s), conferindo seletividade e indices existentes." >> "$PRIORITY_ACTIONS_TMP"
  fi
  if [ "$QUERY_IMPROVEMENT_COUNT" -gt 0 ]; then
    echo "MELHORIA|queries|Priorizar analise das $QUERY_IMPROVEMENT_COUNT recomendacoes de query com maior custo." >> "$PRIORITY_ACTIONS_TMP"
  fi
  if [ "$PROFILE_RISK_COUNT_HTML" -gt 0 ]; then
    echo "ATENCAO|profiles|Revisar $PROFILE_RISK_COUNT_HTML configuracao(oes) de profile fora da politica recomendada." >> "$PRIORITY_ACTIONS_TMP"
  fi
fi
if [ ! -s "$PRIORITY_ACTIONS_TMP" ]; then
  echo "OK|ambiente|Sem acao prioritaria imediata detectada nesta execucao." >> "$PRIORITY_ACTIONS_TMP"
fi

HEALTH_OUT="$LATEST_DIR/health.out"
DATABASE_OVERVIEW_OUT="$LATEST_DIR/database_overview.out"
TOP_TABLES_OUT="$LATEST_DIR/top_tables.out"
TABLESPACE_FRAGMENTATION_OUT="$LATEST_DIR/tablespace_fragmentation.out"
DB_NAME="$(awk -F'|' '$1=="DATABASE"{print $2; exit}' "$HEALTH_OUT" 2>/dev/null)"
DB_OPEN_MODE="$(awk -F'|' '$1=="DATABASE"{print $3; exit}' "$HEALTH_OUT" 2>/dev/null)"
DB_ROLE="$(awk -F'|' '$1=="DATABASE"{print $4; exit}' "$HEALTH_OUT" 2>/dev/null)"
DB_LOG_MODE="$(awk -F'|' '$1=="DATABASE"{print $5; exit}' "$HEALTH_OUT" 2>/dev/null)"
INSTANCE_NAME_INV="$(awk -F'|' '$1=="INSTANCE"{print $2; exit}' "$HEALTH_OUT" 2>/dev/null)"
INSTANCE_HOST_INV="$(awk -F'|' '$1=="INSTANCE"{print $3; exit}' "$HEALTH_OUT" 2>/dev/null)"
ORACLE_VERSION_INV="$(awk -F'|' '$1=="INSTANCE"{print $4; exit}' "$HEALTH_OUT" 2>/dev/null)"
INSTANCE_STATUS_INV="$(awk -F'|' '$1=="INSTANCE"{print $5; exit}' "$HEALTH_OUT" 2>/dev/null)"
INVALID_OBJECTS_INV="$(awk -F'|' '$1=="INVALID_OBJECTS"{print $2; exit}' "$HEALTH_OUT" 2>/dev/null)"
DB_CREATED_INV="$(awk -F'|' '$1=="DATABASE_OVERVIEW"{print $3; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
INSTANCE_STARTUP_INV="$(awk -F'|' '$1=="INSTANCE_OVERVIEW"{print $6; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
PROCESSES_CURRENT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="processes"{print $3; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
PROCESSES_MAX_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="processes"{print $4; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
PROCESSES_LIMIT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="processes"{print $5; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
PROCESSES_PCT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="processes"{print $6; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
SESSIONS_CURRENT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="sessions"{print $3; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
SESSIONS_MAX_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="sessions"{print $4; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
SESSIONS_LIMIT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="sessions"{print $5; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
SESSIONS_PCT_INV="$(awk -F'|' '$1=="RESOURCE_LIMIT" && $2=="sessions"{print $6; exit}' "$DATABASE_OVERVIEW_OUT" 2>/dev/null)"
[ -n "$DB_NAME" ] || DB_NAME="N/A"
[ -n "$DB_OPEN_MODE" ] || DB_OPEN_MODE="N/A"
[ -n "$DB_ROLE" ] || DB_ROLE="N/A"
[ -n "$DB_LOG_MODE" ] || DB_LOG_MODE="N/A"
[ -n "$INSTANCE_NAME_INV" ] || INSTANCE_NAME_INV="N/A"
[ -n "$INSTANCE_HOST_INV" ] || INSTANCE_HOST_INV="$HOST"
[ -n "$ORACLE_VERSION_INV" ] || ORACLE_VERSION_INV="N/A"
[ -n "$INSTANCE_STATUS_INV" ] || INSTANCE_STATUS_INV="N/A"
[ -n "$INVALID_OBJECTS_INV" ] || INVALID_OBJECTS_INV="0"
[ -n "$DB_CREATED_INV" ] || DB_CREATED_INV="N/A"
[ -n "$INSTANCE_STARTUP_INV" ] || INSTANCE_STARTUP_INV="N/A"
[ -n "$PROCESSES_CURRENT_INV" ] || PROCESSES_CURRENT_INV="0"
[ -n "$PROCESSES_MAX_INV" ] || PROCESSES_MAX_INV="0"
[ -n "$PROCESSES_LIMIT_INV" ] || PROCESSES_LIMIT_INV="0"
[ -n "$PROCESSES_PCT_INV" ] || PROCESSES_PCT_INV="0"
[ -n "$SESSIONS_CURRENT_INV" ] || SESSIONS_CURRENT_INV="0"
[ -n "$SESSIONS_MAX_INV" ] || SESSIONS_MAX_INV="0"
[ -n "$SESSIONS_LIMIT_INV" ] || SESSIONS_LIMIT_INV="0"
[ -n "$SESSIONS_PCT_INV" ] || SESSIONS_PCT_INV="0"

html_escape() {
  sed \
    -e 's/\&/\&amp;/g' \
    -e 's/</\&lt;/g' \
    -e 's/>/\&gt;/g' \
    -e 's/"/\&quot;/g'
}

CLIENT_LOGO_HTML=""
SIGNATURE_LOGO_HTML=""
if [ -n "$CLIENT_LOGO_URL" ]; then
  ESC_CLIENT_LOGO_URL="$(printf '%s' "$CLIENT_LOGO_URL" | html_escape)"
  CLIENT_LOGO_HTML="<img src=\"$ESC_CLIENT_LOGO_URL\" alt=\"Logo cliente\">"
fi
if [ -n "$SIGNATURE_LOGO_URL" ]; then
  ESC_SIGNATURE_LOGO_URL="$(printf '%s' "$SIGNATURE_LOGO_URL" | html_escape)"
  SIGNATURE_LOGO_HTML="<img src=\"$ESC_SIGNATURE_LOGO_URL\" alt=\"Assinatura\">"
fi

if [ "$RAG_ENABLED" = "true" ]; then
  if command -v "$PYTHON3" >/dev/null 2>&1 && [ -f "$ROOT_DIR/ai/local_rag.py" ]; then
    "$PYTHON3" "$ROOT_DIR/ai/local_rag.py" \
      --root "$ROOT_DIR" \
      --latest "$LATEST_DIR" \
      --max-items "${RAG_MAX_ITEMS:-8}" || echo "Local RAG failed; continuing without RAG context."
  else
    echo "Local RAG not executed. Check PYTHON3=$PYTHON3 and $ROOT_DIR/ai/local_rag.py"
    : > "$RAG_CONTEXT_OUT"
  fi
else
  : > "$RAG_CONTEXT_OUT"
fi

cat > "$ACTION_PLAN" <<EOF
# Oracle DBRE Action Plan

Run ID: $RUN_ID
Client: $CLIENT
Environment: $ENVIRONMENT
Host: $HOST
SID: $SID

Mode: recommendation only. No corrective action is executed automatically.

## DBRE Health Score

Overall score: $OVERALL_SCORE/100
Trend: $TREND_TEXT

Domain scores:

- Availability: $AVAILABILITY_SCORE
- Capacity: $CAPACITY_SCORE
- Backup/Recovery: $BACKUP_SCORE
- Performance: $PERFORMANCE_SCORE
- Security: $SECURITY_SCORE
- Operations: $OPERATIONS_SCORE

EOF

if [ "$RAG_ENABLED" = "true" ] && [ -s "$RAG_CONTEXT_MD" ]; then
  {
    echo "## Base de Conhecimento DBRE"
    echo
    echo "RAG local habilitado. Nenhuma API externa foi chamada."
    echo
    sed '1d' "$RAG_CONTEXT_MD"
    echo
  } >> "$ACTION_PLAN"
fi

if [ "$COUNT" -eq 0 ]; then
  cat >> "$ACTION_PLAN" <<EOF
## Summary

No findings were detected by the collector.
EOF
else
  echo "## Priority Findings" >> "$ACTION_PLAN"
  echo >> "$ACTION_PLAN"
  IDX=1
  while IFS='|' read -r SEVERITY CHECK RUNBOOK MESSAGE; do
    [ -n "$CHECK" ] || continue
    {
      echo "### $IDX. $(echo "$SEVERITY" | tr '[:lower:]' '[:upper:]') - $CHECK"
      echo
      echo "- Summary: $MESSAGE"
      echo "- Runbook: $RUNBOOK"
      echo "- Requires approval: true"
      echo "- Auto execute: false"
      echo "- Next steps:"
      case "$RUNBOOK" in
        add_datafile)
          echo "  - Review current usage and effective usage considering AUTOEXTEND/MAXSIZE."
          echo "  - Confirm if existing datafiles can still grow and if filesystem has enough free space."
          echo "  - Add datafile only when effective free space is not enough for the expected growth window."
          echo "  - Validate tablespace usage after approved execution."
          TS_NAME="$(printf '%s\n' "$MESSAGE" | sed -n 's/^Tablespace \([^ ]*\).*/\1/p')"
          if [ -n "$TS_NAME" ] && [ -f "$METRICS_JSON" ]; then
            LAST_FILE="$(grep -o "\"tablespace\":\"$TS_NAME\"[^}]*" "$METRICS_JSON" | sed -n 's/.*"file_name":"\([^"]*\)".*/\1/p' | tail -1)"
            if [ -n "$LAST_FILE" ]; then
              FILE_DIR="$(dirname "$LAST_FILE")"
              FILE_BASE="$(basename "$LAST_FILE")"
              NEXT_FILE="$(printf '%s\n' "$FILE_BASE" | awk '
                {
                  base=$0
                  if (match(base, /^[A-Za-z_]+[0-9]+\.dbf$/)) {
                    prefix=base
                    sub(/[0-9]+\.dbf$/, "", prefix)
                    number=base
                    sub(/^[A-Za-z_]+/, "", number)
                    sub(/\.dbf$/, "", number)
                    width=length(number)
                    next_num=number+1
                    printf "%s%0*d.dbf", prefix, width, next_num
                  }
                }
              ')"
              [ -n "$NEXT_FILE" ] || NEXT_FILE="${TS_NAME}_NEXT.dbf"
              echo "- Suggested SQL draft:"
              echo
              echo "COMANDO:"
              echo "------------------------------------------------------------"
              echo "ALTER TABLESPACE $TS_NAME ADD DATAFILE"
              echo "'$FILE_DIR/$NEXT_FILE'"
              case "$TS_NAME" in
                SYSTEM)
                  echo "SIZE 2G AUTOEXTEND ON NEXT 512M MAXSIZE 8G;"
                  ;;
                SYSAUX)
                  echo "SIZE 4G AUTOEXTEND ON NEXT 512M MAXSIZE 16G;"
                  ;;
                *)
                  echo "SIZE 20G AUTOEXTEND ON NEXT 1G MAXSIZE 32G;"
                  ;;
              esac
              echo "------------------------------------------------------------"
              echo
            fi
          fi
          ;;
        diagnose_job)
          echo "  - Review DBA_SCHEDULER_JOB_RUN_DETAILS for the full error stack."
          echo "  - Inspect the referenced procedure/package line in the error."
          echo "  - Confirm business impact before changing the job."
          ;;
        rman_failed)
          echo "  - Confirm whether backups are written outside the configured RMAN path."
          echo "  - Run LIST BACKUP SUMMARY in RMAN."
          echo "  - Review backup scheduling and logs."
          echo "  - Do not delete archive logs before backup validity is confirmed."
          echo "- Diagnostic commands:"
          echo
          echo "COMANDO:"
          echo "------------------------------------------------------------"
          echo "rman target / <<'RMAN'"
          echo "LIST BACKUP SUMMARY;"
          echo "LIST BACKUP OF DATABASE COMPLETED AFTER 'SYSDATE-7';"
          echo "LIST ARCHIVELOG ALL COMPLETED AFTER 'SYSDATE-2';"
          echo "RMAN"
          echo "find ${RMAN_PATH:-/backup/rman} -type f -mtime -7 -ls | tail -50"
          echo "------------------------------------------------------------"
          echo
          ;;
        review_profile)
          echo "  - Review profile security posture and application compatibility."
          echo "  - Avoid changing profiles without confirming password policy impact."
          echo "  - The detailed Profiles section will show real profile names when an ALTER PROFILE draft can be generated safely."
          ;;
        review_index_candidates)
          echo "  - Review SQL plans and predicates before proposing indexes."
          echo "  - Validate cardinality/selectivity and DML impact."
          echo "  - Prefer invisible index testing when available and safe."
          echo "  - The index diagnostics section will show SQL_ID/object-specific commands collected from the real plan entries."
          ;;
        review_alert_log)
          echo "  - Revisar entradas ORA recentes do alert log e correlacionar com eventos DB/OS."
          echo "  - Tratar ORA-00600, ORA-07445, ORA-04030, ORA-04031, corrupcao, media errors e FRA/archive como alta prioridade."
          echo "- Diagnostic commands:"
          echo
          echo "COMANDO:"
          echo "------------------------------------------------------------"
          echo "grep -Ei 'ORA-00600|ORA-07445|ORA-04030|ORA-04031|ORA-01555|ORA-01652|ORA-01653|ORA-01654|ORA-00313|ORA-00312|ORA-01110|ORA-01157|ORA-01187|ORA-01578|ORA-19502|ORA-19809|ORA-19815|ORA-270' '<ALERT_LOG_PATH>' | tail -100"
          echo "adrci exec='show homes; show alert -tail 100'"
          echo "------------------------------------------------------------"
          echo
          ;;
        *)
          echo "  - Review evidence and select an approved runbook."
          ;;
      esac
      echo
    } >> "$ACTION_PLAN"
    IDX=$((IDX + 1))
  done < "$TMP_ITEMS"
fi

cat >> "$ACTION_PLAN" <<EOF
## Query Improvement Recommendations

As queries de diagnostico ja foram executadas pelo agente. Abaixo ficam somente as melhorias sugeridas com base nas evidencias coletadas.

EOF

if [ -f "$LATEST_DIR/query_recommendations.out" ]; then
  awk -F'|' '$1=="QUERY_REC"{ if (!seen[$2 "|" $4]++) print $2 "|" $3 "|" $4 "|" $5 "|" $6 "|" $7 "|" $8 }' "$LATEST_DIR/query_recommendations.out" | head -25 | while IFS='|' read -r SQL_ID SCHEMA CATEGORY SEVERITY EVIDENCE RECOMMENDATION SQL_TEXT; do
    [ -n "$SQL_ID" ] || continue
    cat >> "$ACTION_PLAN" <<EOF
### $SEVERITY - $CATEGORY - SQL_ID $SQL_ID

- Schema: $SCHEMA
- Evidence: $EVIDENCE
- Recommendation: $RECOMMENDATION
- SQL sample: $SQL_TEXT

EOF
  done
else
  cat >> "$ACTION_PLAN" <<EOF
Nenhuma recomendacao automatica de query foi gerada nesta coleta.

EOF
fi

cat >> "$ACTION_PLAN" <<EOF
## Index Creation Recommendations

O agente agrega recomendacoes por tabela e lista de colunas, evitando sugerir o mesmo indice para varios SQL_IDs com o mesmo padrao. O CREATE INDEX so aparece quando nao foi encontrado indice valido e visivel com a mesma lista inicial de colunas. Validar seletividade, estatisticas, indices existentes e impacto em DML antes da aprovacao.

EOF

if [ -f "$LATEST_DIR/index_recommendations.out" ]; then
  awk -F'|' '$1=="INDEX_RECOMMENDATION"{print}' "$LATEST_DIR/index_recommendations.out" | while IFS='|' read -r TYPE RANK OWNER OBJECT SQL_ID EXEC BUFFERS DISK COLS CREATE_SQL EVIDENCE; do
    [ -n "$OWNER" ] || continue
    COLS_IN="$(printf '%s' "$COLS" | sed "s/, /','/g")"
    RISK_LEVEL="$(printf '%s\n' "$EVIDENCE" | sed -n 's/^Risco \([^:]*\):.*/\1/p')"
    [ -n "$RISK_LEVEL" ] || RISK_LEVEL="REVISAO"
    EXISTING_INDEXES="$(awk -F'|' -v rank="$RANK" '$1=="INDEX_EXISTING" && $2==rank {print "- " $3 "." $5 " (" $6 ", " $7 ", " $8 "): " $11 " | distinct_keys=" $9 " | clustering_factor=" $10}' "$LATEST_DIR/index_recommendations.out")"
    [ -n "$EXISTING_INDEXES" ] || EXISTING_INDEXES="- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS."
    cat >> "$ACTION_PLAN" <<EOF
### INDEX - $OWNER.$OBJECT - SQL_ID(s) $SQL_ID

- Evidence: $EVIDENCE
- Risco de revisao: $RISK_LEVEL
- Columns inferred: $COLS
- Aggregated executions: $EXEC
- Aggregated buffer gets: $BUFFERS
- Aggregated disk reads: $DISK
- Existing indexes on table:
$EXISTING_INDEXES

Validation SQL:
------------------------------------------------------------
select i.owner, i.index_name, i.status, i.visibility,
       listagg(ic.column_name, ', ') within group (order by ic.column_position) columns
from dba_indexes i
join dba_ind_columns ic
  on ic.index_owner = i.owner
 and ic.index_name = i.index_name
 and ic.table_owner = i.table_owner
 and ic.table_name = i.table_name
where i.table_owner = '$OWNER'
  and i.table_name = '$OBJECT'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = '$OWNER'
  and table_name = '$OBJECT'
  and column_name in ('$COLS_IN')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
$CREATE_SQL
------------------------------------------------------------

EOF
  done
else
  cat >> "$ACTION_PLAN" <<EOF
Nenhuma recomendacao de CREATE INDEX foi gerada nesta coleta.

EOF
fi

{
  echo "-- Oracle DBRE Agent - comandos sugeridos para aprovacao DBA"
  echo "-- Client: $CLIENT"
  echo "-- Environment: $ENVIRONMENT"
  echo "-- Host: $HOST"
  echo "-- SID: $SID"
  echo "-- Run ID: $RUN_ID"
  echo "-- Gerado em: $(date '+%Y-%m-%d %H:%M:%S')"
  echo "--"
  echo "-- ATENCAO:"
  echo "-- 1. Este arquivo nao foi executado automaticamente."
  echo "-- 2. Revisar seletividade, impacto, backup, janela e rollback antes de aprovar."
  echo "-- 3. Execute somente os blocos aprovados pelo DBA responsavel."
  echo
  echo "set echo on"
  echo "set timing on"
  echo
} > "$SUGGESTED_SQL"

if [ -f "$LATEST_DIR/index_recommendations.out" ]; then
  awk -F'|' '$1=="INDEX_RECOMMENDATION"{print}' "$LATEST_DIR/index_recommendations.out" | while IFS='|' read -r TYPE RANK OWNER OBJECT SQL_ID EXEC BUFFERS DISK COLS CREATE_SQL EVIDENCE; do
    [ -n "$CREATE_SQL" ] || continue
    {
      echo "-- ============================================================"
      echo "-- CREATE INDEX sugerido - rank $RANK - $OWNER.$OBJECT"
      echo "-- SQL_ID(s): $SQL_ID"
      echo "-- Colunas: $COLS"
      echo "-- Evidencia: Exec=$EXEC Buffers=$BUFFERS Disk=$DISK"
      echo "-- Validar seletividade, estatisticas, indices existentes e impacto em DML."
      echo "-- $EVIDENCE"
      echo "$CREATE_SQL"
      echo
    } >> "$SUGGESTED_SQL"
  done
fi

if [ -f "$LATEST_DIR/profiles.out" ]; then
  awk -F'|' '
    $1=="PROFILE_RISK" {
      target=""
      if ($3=="FAILED_LOGIN_ATTEMPTS") target="10"
      else if ($3=="PASSWORD_LIFE_TIME") target="180"
      else if ($3=="PASSWORD_LOCK_TIME") target="1"
      else if ($3=="PASSWORD_GRACE_TIME") target="7"
      else if ($3=="PASSWORD_REUSE_TIME") target="365"
      else if ($3=="PASSWORD_REUSE_MAX") target="10"
      if (target != "") print "ALTER PROFILE " $2 " LIMIT " $3 " " target ";"
    }
  ' "$LATEST_DIR/profiles.out" | sort -u | while IFS= read -r PROFILE_SQL; do
    [ -n "$PROFILE_SQL" ] || continue
    {
      echo "-- ============================================================"
      echo "-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar"
      echo "$PROFILE_SQL"
      echo
    } >> "$SUGGESTED_SQL"
  done
fi

if [ -f "$HEALTH_OUT" ]; then
  awk -F'|' '$1=="INVALID_OBJECT_DETAIL"{print $2 "|" $3 "|" $4}' "$HEALTH_OUT" | while IFS='|' read -r OBJ_OWNER OBJ_TYPE OBJ_NAME; do
    [ -n "$OBJ_OWNER" ] || continue
    case "$OBJ_TYPE" in
      "PACKAGE BODY") FIX_SQL="ALTER PACKAGE $OBJ_OWNER.$OBJ_NAME COMPILE BODY;" ;;
      "PACKAGE") FIX_SQL="ALTER PACKAGE $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "VIEW") FIX_SQL="ALTER VIEW $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "TRIGGER") FIX_SQL="ALTER TRIGGER $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "PROCEDURE") FIX_SQL="ALTER PROCEDURE $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "FUNCTION") FIX_SQL="ALTER FUNCTION $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "MATERIALIZED VIEW") FIX_SQL="ALTER MATERIALIZED VIEW $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      "SYNONYM") FIX_SQL="ALTER SYNONYM $OBJ_OWNER.$OBJ_NAME COMPILE;" ;;
      *) FIX_SQL="EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => '$OBJ_OWNER', compile_all => false);" ;;
    esac
    {
      echo "-- ============================================================"
      echo "-- Recompilacao sugerida - $OBJ_OWNER.$OBJ_NAME ($OBJ_TYPE)"
      echo "-- Se continuar invalido, consultar DBA_ERRORS."
      echo "$FIX_SQL"
      echo
    } >> "$SUGGESTED_SQL"
  done
fi

{
  echo "-- ============================================================"
  echo "-- Validacoes recomendadas antes/depois"
  echo "select owner, object_type, object_name, status from dba_objects where status <> 'VALID' and owner not in ('SYS','SYSTEM') order by owner, object_type, object_name;"
  echo "select profile, resource_name, limit from dba_profiles where resource_type = 'PASSWORD' order by profile, resource_name;"
  echo "exit"
} >> "$SUGGESTED_SQL"
cat > "$RECOMMENDATIONS_JSON" <<EOF
{
  "run_id": "$RUN_ID",
  "mode": "RECOMMEND_APPROVAL",
  "auto_execute": false,
  "recommendation_count": $COUNT,
  "message": "Shell analyzer generated action_plan.md. Corrective actions require approval."
}
EOF

cat > "$ACTION_PLAN_HTML" <<EOF
<!doctype html>
<html lang="pt-br">
<head>
<meta charset="utf-8">
<style>
body { margin:0; padding:0; background:#f3f6f8; color:#1f2933; font-family:Arial,Helvetica,sans-serif; font-size:14px; }
.wrap { width:calc(100% - 32px); max-width:none; margin:0 auto; padding:16px; box-sizing:border-box; }
.header { background:#12395b; color:#fff; padding:22px 24px; border-radius:8px 8px 0 0; }
.header h1 { margin:0 0 8px 0; font-size:24px; }
.brand { display:table; width:100%; }
.brand-text { display:table-cell; vertical-align:middle; }
.brand-logo { display:table-cell; width:240px; text-align:right; vertical-align:middle; }
.brand-logo img { max-width:220px; max-height:74px; background:#fff; border-radius:6px; padding:8px; }
.signature { background:#fff; border:1px solid #d9e2ec; padding:14px 18px; margin-bottom:14px; text-align:right; }
.signature img { max-width:220px; max-height:70px; }
.meta { color:#d9e8f5; font-size:13px; }
.panel { background:#fff; border:1px solid #d9e2ec; padding:18px; margin-bottom:14px; overflow:hidden; }
.grid { display:table; width:100%; border-spacing:10px; margin:8px -10px; }
.card { display:table-cell; background:#fff; border:1px solid #d9e2ec; padding:14px; border-radius:6px; width:25%; }
.mini-card { display:table-cell; background:#f8fafc; border:1px solid #d9e2ec; padding:12px; border-radius:6px; width:20%; }
.label { color:#52606d; text-transform:uppercase; font-size:11px; font-weight:bold; }
.value { font-size:24px; font-weight:bold; margin-top:5px; }
.mini-value { font-size:22px; font-weight:bold; color:#12395b; margin-bottom:3px; }
.mini-title { color:#334e68; font-size:12px; font-weight:bold; }
.exec-summary { background:#f8fafc; border:1px solid #d9e2ec; border-left:6px solid $SCORE_COLOR; padding:14px 16px; margin-bottom:14px; }
.exec-summary h2 { margin:0 0 8px 0; color:#12395b; font-size:20px; }
.exec-line { color:#102a43; font-size:14px; line-height:1.45; }
.semaphore-grid { display:table; width:100%; border-spacing:10px; margin:8px -10px; }
.semaphore-card { display:table-cell; background:#fff; border:1px solid #d9e2ec; padding:12px; border-radius:6px; width:12.5%; }
.semaphore-title { color:#334e68; font-size:12px; font-weight:bold; margin-bottom:8px; }
.semaphore-status { display:inline-block; border-radius:999px; padding:5px 9px; color:#fff; font-size:11px; font-weight:bold; }
.semaphore-status.ok { background:#16803c; }
.semaphore-status.warning { background:#b7791f; }
.semaphore-status.critical { background:#b42318; }
.priority-list { margin:0; padding-left:18px; color:#102a43; }
.priority-list li { margin:7px 0; line-height:1.45; }
.tag { display:inline-block; border-radius:4px; padding:3px 7px; color:#fff; font-size:11px; font-weight:bold; margin-right:6px; }
.tag.CRITICO { background:#b42318; }
.tag.ATENCAO { background:#b7791f; }
.tag.MELHORIA { background:#1f4e79; }
.tag.OK { background:#16803c; }
.delta-pos { color:#16803c; font-weight:bold; }
.delta-neg { color:#b42318; font-weight:bold; }
.delta-base { color:#52606d; font-weight:bold; }
.critical { color:#b42318; }
.warning { color:#b7791f; }
.info { color:#1f4e79; }
.ok { color:#16803c; }
table { width:100%; border-collapse:collapse; margin-top:10px; table-layout:fixed; }
th, td { border:1px solid #d9e2ec; padding:8px; text-align:left; vertical-align:top; overflow-wrap:anywhere; word-break:break-word; }
th { background:#eef4f8; color:#12395b; }
.nowrap { white-space:nowrap; }
.object-name { white-space:nowrap; word-break:normal; overflow-wrap:normal; overflow:hidden; text-overflow:ellipsis; font-size:12px; line-height:1.25; }
.index-name { white-space:nowrap; word-break:normal; overflow-wrap:normal; overflow:hidden; text-overflow:ellipsis; font-size:12px; line-height:1.25; }
.single-line { white-space:nowrap; word-break:normal; overflow-wrap:normal; overflow:hidden; text-overflow:ellipsis; font-size:12px; line-height:1.25; }
.sql-cell { font-family:Consolas, 'Courier New', monospace; font-size:12px; line-height:1.35; white-space:normal; overflow-wrap:anywhere; word-break:break-word; }
.detail-row td { background:#eaf4fb; border-top:2px solid #7aaed6; color:#12395b; }
.detail-title { color:#12395b; font-size:12px; font-weight:bold; text-transform:uppercase; margin-bottom:6px; }
.detail-text { color:#102a43; font-size:13px; line-height:1.45; overflow-wrap:anywhere; word-break:break-word; }
.tablespace-chart { margin-top:12px; }
.ts-row { display:table; width:100%; border-bottom:1px solid #d9e2ec; padding:10px 0; }
.ts-name { display:table-cell; width:160px; font-weight:bold; color:#12395b; vertical-align:middle; }
.ts-bars { display:table-cell; vertical-align:middle; }
.ts-meta { display:table-cell; width:260px; font-size:12px; color:#334e68; vertical-align:middle; padding-left:14px; }
.bar-label { display:inline-block; width:92px; color:#52606d; font-size:11px; }
.bar-track { display:inline-block; width:calc(100% - 120px); height:12px; background:#e5e7eb; border-radius:999px; overflow:hidden; vertical-align:middle; }
.bar-used { height:12px; background:#b7791f; border-radius:999px; }
.bar-effective { height:12px; background:#1f4e79; border-radius:999px; }
.size-bar-track { height:16px; background:#e5e7eb; border-radius:999px; overflow:hidden; margin-top:10px; }
.size-bar-current { height:16px; background:#1f4e79; border-radius:999px; }
.size-bar-forecast { height:16px; background:#7aaed6; border-radius:999px; }
.badge { display:inline-block; border-radius:4px; padding:4px 7px; color:#fff; font-size:11px; font-weight:bold; }
.badge.critical { background:#b42318; color:#fff; }
.badge.warning { background:#b7791f; color:#fff; }
.badge.info { background:#1f4e79; color:#fff; }
pre { background:#f8fafc; color:#111827; border:1px solid #cbd5e1; padding:12px; border-radius:6px; overflow:auto; white-space:pre-wrap; overflow-wrap:anywhere; word-break:break-word; box-sizing:border-box; max-width:100%; font-family:Consolas, 'Courier New', monospace; font-size:13px; line-height:1.45; }
.command-block { background:#f8fafc; color:#111827; border:1px solid #cbd5e1; padding:14px; border-radius:6px; overflow:auto; white-space:pre-wrap; overflow-wrap:anywhere; word-break:break-word; box-sizing:border-box; max-width:100%; font-family:Consolas, 'Courier New', monospace; font-size:13px; line-height:1.45; margin:12px 0; }
.note { color:#52606d; font-size:12px; }
.score-hero { background:#ffffff; border:1px solid #d9e2ec; border-left:8px solid $SCORE_COLOR; padding:22px; margin-bottom:14px; }
.score-number { font-size:58px; line-height:1; font-weight:bold; color:$SCORE_COLOR; }
.score-pill { display:inline-block; background:$SCORE_BG; color:$SCORE_COLOR; border:1px solid $SCORE_COLOR; border-radius:999px; padding:6px 12px; font-weight:bold; font-size:12px; }
.bar-wrap { background:#e5e7eb; height:10px; border-radius:999px; overflow:hidden; }
.bar { height:10px; background:#1f4e79; border-radius:999px; }
.rag-card { border:1px solid #d9e2ec; border-left:4px solid #1f4e79; background:#f8fafc; padding:12px; margin:10px 0; border-radius:6px; }
.rag-title { color:#12395b; font-size:15px; font-weight:bold; margin-bottom:6px; }
.rag-meta { color:#52606d; font-size:12px; margin-bottom:6px; }
.rag-text { color:#102a43; font-size:13px; line-height:1.45; margin:4px 0; overflow-wrap:anywhere; word-break:break-word; }
.rag-source { color:#52606d; font-size:12px; font-family:Consolas,'Courier New',monospace; }
.checklist { margin:0; padding-left:18px; color:#102a43; line-height:1.55; }
.status-new { color:#1f4e79; font-weight:bold; }
.status-recurring { color:#b42318; font-weight:bold; }
.status-watch { color:#b7791f; font-weight:bold; }
</style>
</head>
<body>
<div class="wrap">
  <div class="header">
    <div class="brand">
      <div class="brand-text">
        <h1>Oracle DBRE Action Plan</h1>
        <div class="meta">Client: $CLIENT | Environment: $ENVIRONMENT | Host: $HOST | SID: $SID | Run ID: $RUN_ID</div>
      </div>
      <div class="brand-logo">$CLIENT_LOGO_HTML</div>
    </div>
  </div>
  <div class="score-hero" style="background:#ffffff;border:1px solid #d9e2ec;border-left:8px solid $SCORE_COLOR;padding:22px;margin-bottom:14px;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-collapse:collapse;border:0;margin:0;">
      <tr>
        <td style="border:0;padding:0 18px 0 0;vertical-align:middle;width:160px;">
          <div style="width:132px;height:132px;border-radius:50%;background:$SCORE_BG;border:6px solid $SCORE_COLOR;text-align:center;">
            <div style="font-size:44px;line-height:48px;font-weight:bold;color:$SCORE_COLOR;padding-top:27px;">$OVERALL_SCORE</div>
            <div style="font-size:12px;color:$SCORE_COLOR;font-weight:bold;">/ 100</div>
          </div>
        </td>
        <td style="border:0;padding:0;vertical-align:middle;">
          <h2 style="margin:0 0 8px 0;color:#12395b;font-size:24px;">DBRE Health Score</h2>
          <div style="margin-bottom:10px;">
            <span class="score-pill" style="display:inline-block;background:$SCORE_BG;color:$SCORE_COLOR;border:1px solid $SCORE_COLOR;border-radius:999px;padding:6px 12px;font-weight:bold;font-size:12px;">$SCORE_LABEL</span>
            <span style="display:inline-block;margin-left:8px;color:#52606d;font-size:13px;">Trend: <strong>$TREND_TEXT</strong></span>
          </div>
          <div style="color:#334e68;font-size:14px;line-height:1.45;">
            Score operacional consolidado do ambiente Oracle, ponderando disponibilidade, capacidade, backup, performance, seguranca e operacao.
          </div>
        </td>
      </tr>
    </table>
  </div>
  <div class="exec-summary">
    <h2>Resumo Executivo</h2>
    <div class="exec-line"><strong>Status:</strong> $EXEC_SUMMARY_STATUS</div>
    <div class="exec-line"><strong>Principais frentes:</strong> $QUERY_IMPROVEMENT_COUNT melhoria(s) de query, $INDEX_RECOMMENDATION_COUNT CREATE INDEX sugerido(s), $PROFILE_RISK_COUNT_HTML risco(s) de profile, $CRITICAL_COUNT critico(s), $WARNING_COUNT atencao.</div>
  </div>
  <div class="panel">
    <h2>Evolucao Desde o Ultimo Relatorio</h2>
    <p class="note">Compara a coleta atual com o relatorio anterior salvo no historico local do agente. Reducao em itens pendentes indica que a melhoria foi aplicada, deixou de aparecer como evidencia ou teve impacto positivo na priorizacao.</p>
    <table>
      <tr><th>Indicador</th><th>Anterior</th><th>Atual</th><th>Leitura</th></tr>
      <tr><td>Score geral</td><td>${PREVIOUS_IMPROVEMENT_SCORE:-baseline}</td><td>$OVERALL_SCORE</td><td>$SCORE_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Score performance</td><td>${PREVIOUS_IMPROVEMENT_PERFORMANCE:-baseline}</td><td>$PERFORMANCE_SCORE</td><td>$PERFORMANCE_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Melhorias de query pendentes</td><td>${PREVIOUS_QUERY_IMPROVEMENTS:-baseline}</td><td>$QUERY_IMPROVEMENT_COUNT</td><td>$QUERY_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>CREATE INDEX para aprovacao</td><td>${PREVIOUS_INDEX_RECOMMENDATIONS:-baseline}</td><td>$INDEX_RECOMMENDATION_COUNT</td><td>$INDEX_RECOMMENDATION_DELTA_TEXT</td></tr>
      <tr><td>Revisoes de indice</td><td>${PREVIOUS_INDEX_CANDIDATES:-baseline}</td><td>$INDEX_CANDIDATE_COUNT</td><td>$INDEX_CANDIDATE_DELTA_TEXT</td></tr>
      <tr><td>Riscos de profile</td><td>${PREVIOUS_PROFILE_RISKS:-baseline}</td><td>$PROFILE_RISK_COUNT_HTML</td><td>$PROFILE_RISK_DELTA_TEXT</td></tr>
      <tr><td>Findings criticos</td><td>${PREVIOUS_IMPROVEMENT_CRITICAL:-baseline}</td><td>$CRITICAL_COUNT</td><td>$CRITICAL_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Findings de atencao</td><td>${PREVIOUS_IMPROVEMENT_WARNING:-baseline}</td><td>$WARNING_COUNT</td><td>$WARNING_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Execucoes impactadas por indices sugeridos</td><td>${PREVIOUS_INDEX_EXECS:-baseline}</td><td>$INDEX_RECOMMENDATION_EXECS</td><td>$INDEX_EXECS_DELTA_TEXT</td></tr>
      <tr><td>Buffer gets impactados por indices sugeridos</td><td>${PREVIOUS_INDEX_BUFFERS:-baseline}</td><td>$INDEX_RECOMMENDATION_BUFFERS</td><td>$INDEX_BUFFERS_DELTA_TEXT</td></tr>
    </table>
  </div>
EOF

if [ "$RAG_ENABLED" = "true" ] && [ -s "$RAG_CONTEXT_OUT" ]; then
  cat >> "$ACTION_PLAN_HTML" <<EOF
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Base de Conhecimento DBRE</h2>
    <p class="note">RAG local sem IA externa: o agente cruza as evidencias coletadas com runbooks e politicas do proprio pacote. Nenhum token ou API externa foi usado.</p>
EOF
  while IFS='|' read -r RAG_TYPE RAG_SEVERITY RAG_TITLE RAG_EVIDENCE RAG_GUIDANCE RAG_VALIDATION RAG_SOURCE; do
    [ "$RAG_TYPE" = "RAG_CONTEXT" ] || continue
    ESC_RAG_SEVERITY="$(printf '%s' "$RAG_SEVERITY" | html_escape)"
    ESC_RAG_TITLE="$(printf '%s' "$RAG_TITLE" | html_escape)"
    ESC_RAG_EVIDENCE="$(printf '%s' "$RAG_EVIDENCE" | html_escape)"
    ESC_RAG_GUIDANCE="$(printf '%s' "$RAG_GUIDANCE" | html_escape)"
    ESC_RAG_VALIDATION="$(printf '%s' "$RAG_VALIDATION" | html_escape)"
    ESC_RAG_SOURCE="$(printf '%s' "$RAG_SOURCE" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
    <div class="rag-card">
      <div class="rag-title">$ESC_RAG_TITLE</div>
      <div class="rag-meta">Severidade de referencia: <strong>$ESC_RAG_SEVERITY</strong> | Fonte: <span class="rag-source">$ESC_RAG_SOURCE</span></div>
      <div class="rag-text"><strong>Evidencia:</strong> $ESC_RAG_EVIDENCE</div>
      <div class="rag-text"><strong>Orientacao:</strong> $ESC_RAG_GUIDANCE</div>
      <div class="rag-text"><strong>Validacao:</strong> $ESC_RAG_VALIDATION</div>
    </div>
EOF
  done < "$RAG_CONTEXT_OUT"
  cat >> "$ACTION_PLAN_HTML" <<EOF
  </div>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Acoes Prioritarias</h2>
    <ol class="priority-list">
EOF

while IFS='|' read -r ACTION_LEVEL ACTION_CHECK ACTION_TEXT; do
  [ -n "$ACTION_LEVEL" ] || continue
  ESC_ACTION_TEXT="$(printf '%s' "$ACTION_TEXT" | html_escape)"
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <li><span class="tag $ACTION_LEVEL">$ACTION_LEVEL</span>$ESC_ACTION_TEXT</li>
EOF
done < "$PRIORITY_ACTIONS_TMP"

cat >> "$ACTION_PLAN_HTML" <<EOF
    </ol>
  </div>
  <div class="panel">
    <h2>Runbooks Tecnicos Por Finding</h2>
    <p class="note">Resumo operacional para analise DBA: causa provavel, impacto, validacao e acao recomendada. Nenhuma correcao e executada automaticamente.</p>
    <table>
      <tr><th>Severidade</th><th>Finding</th><th>Causa Provavel</th><th>Impacto</th><th>Validacao</th><th>Acao Recomendada</th></tr>
EOF

while IFS='|' read -r SEVERITY CHECK RUNBOOK MESSAGE; do
  [ -n "$CHECK" ] || continue
  CAUSE="Evidencia operacional detectada pelo coletor."
  IMPACT="Pode afetar disponibilidade, performance ou governanca se permanecer recorrente."
  VALIDATION="Revisar arquivo de evidencia em output/latest e confirmar no banco antes de qualquer acao."
  ACTION="Seguir runbook $RUNBOOK e registrar decisao/aprovacao."
  case "$CHECK" in
    tablespace_usage) CAUSE="Tablespace com uso efetivo elevado ou pouco espaco para crescimento."; IMPACT="Risco de falha em DML, carga, job ou indisponibilidade por falta de espaco."; VALIDATION="Validar tablespaces.out, datafiles.out, filesystem e crescimento recente."; ACTION="Avaliar autoextend, adicionar datafile ou planejar limpeza/arquivamento." ;;
    filesystem_free) CAUSE="Filesystem de backup/archive/datafile com pouco espaco livre."; IMPACT="Risco de falha de backup, archive log ou crescimento de datafiles."; VALIDATION="Validar output/latest/filesystems.out e df -h no servidor."; ACTION="Liberar espaco, expandir volume ou ajustar retencao." ;;
    rman_backup_age|rman_bad_status|rman_path) CAUSE="Backup fisico RMAN ausente, antigo ou com status diferente de COMPLETED."; IMPACT="Risco de recuperacao incompleta ou indisponivel em incidente."; VALIDATION="Validar rman_status.out, catalog/controlfile e logs RMAN."; ACTION="Corrigir job RMAN, executar backup e programar RESTORE VALIDATE." ;;
    datapump_age|datapump_failed_status|datapump_unknown_status|datapump_log_missing) CAUSE="Backup logico Data Pump sem evidencia recente de conclusao com sucesso."; IMPACT="Risco de falta de copia logica recente para recuperacao granular/logistica."; VALIDATION="Validar log Data Pump, dump gerado, horario e mensagens ORA/UDE/EXP/IMP."; ACTION="Corrigir rotina Data Pump e garantir log com conclusao successfully." ;;
    index_candidates) CAUSE="SQLs frequentes com full table scan e predicados candidatos a indice."; IMPACT="Consumo elevado de CPU/I/O/buffer cache e aumento de tempo de resposta."; VALIDATION="Validar plano, seletividade, estatisticas, indices existentes e impacto em DML."; ACTION="Testar indice em ambiente controlado ou ajustar SQL/estatisticas." ;;
    profile_security) CAUSE="Profiles com parametros fora da politica recomendada."; IMPACT="Risco de seguranca, auditoria ou governanca de acesso."; VALIDATION="Validar usuarios afetados e politica de senha/bloqueio do cliente."; ACTION="Ajustar profile em janela aprovada se aderente a politica." ;;
    alert_log_errors) CAUSE="Erro ORA relevante do servidor registrado no alert log."; IMPACT="Pode indicar falha interna, falta de memoria, espaco, corrupcao ou problema de I/O."; VALIDATION="Revisar alert_errors.out, trace relacionado e horario do evento."; ACTION="Tratar causa raiz conforme ORA e recorrencia." ;;
    blocking_session) CAUSE="Sessao bloqueada acima do limite configurado."; IMPACT="Risco de lentidao operacional, fila de transacoes e timeout na aplicacao."; VALIDATION="Validar locks.out, bloqueador, SQL e modulo da aplicacao."; ACTION="Acionar responsavel da aplicacao/DBA e avaliar encerramento somente com aprovacao." ;;
    oracle_job_failed) CAUSE="Job Oracle Scheduler com falha recente."; IMPACT="Rotina operacional pode deixar de executar carga, limpeza, integracao ou manutencao."; VALIDATION="Validar jobs.out e DBA_SCHEDULER_JOB_RUN_DETAILS."; ACTION="Corrigir causa do erro e reprocessar se necessario." ;;
  esac
  ESC_MESSAGE="$(printf '%s' "$MESSAGE" | html_escape)"
  ESC_CAUSE="$(printf '%s' "$CAUSE" | html_escape)"
  ESC_IMPACT="$(printf '%s' "$IMPACT" | html_escape)"
  ESC_VALIDATION="$(printf '%s' "$VALIDATION" | html_escape)"
  ESC_RUN_ACTION="$(printf '%s' "$ACTION" | html_escape)"
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td><span class="badge $SEVERITY">$(printf '%s' "$SEVERITY" | tr '[:lower:]' '[:upper:]')</span></td><td><strong>$(printf '%s' "$CHECK" | html_escape)</strong><br><span class="note">$ESC_MESSAGE</span></td><td>$ESC_CAUSE</td><td>$ESC_IMPACT</td><td>$ESC_VALIDATION</td><td>$ESC_RUN_ACTION</td></tr>
EOF
done < "$TMP_ITEMS"

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Semaforo Por Area</h2>
    <div class="semaphore-grid">
      <div class="semaphore-card"><div class="semaphore-title">Banco</div><span class="semaphore-status $DB_CLASS">$DB_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Listener</div><span class="semaphore-status $LISTENER_CLASS">$LISTENER_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">RMAN</div><span class="semaphore-status $RMAN_CLASS">$RMAN_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Data Pump</div><span class="semaphore-status $DATAPUMP_CLASS">$DATAPUMP_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Capacidade</div><span class="semaphore-status $CAPACITY_CLASS">$CAPACITY_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Performance</div><span class="semaphore-status $PERFORMANCE_CLASS">$PERFORMANCE_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Seguranca</div><span class="semaphore-status $SECURITY_CLASS">$SECURITY_LABEL</span></div>
      <div class="semaphore-card"><div class="semaphore-title">Jobs</div><span class="semaphore-status $JOBS_CLASS">$JOBS_LABEL</span></div>
    </div>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Deteccao de Regressao</h2>
    <table>
      <tr><th>Indicador</th><th>Atual</th><th>Anterior</th><th>Delta</th></tr>
      <tr><td>Score Geral</td><td>$OVERALL_SCORE</td><td>${PREVIOUS_SCORE:-baseline}</td><td>$TREND_DELTA</td></tr>
      <tr><td>Disponibilidade</td><td>$AVAILABILITY_SCORE</td><td>${PREVIOUS_AVAILABILITY:-baseline}</td><td>$AVAILABILITY_DELTA</td></tr>
      <tr><td>Capacidade</td><td>$CAPACITY_SCORE</td><td>${PREVIOUS_CAPACITY:-baseline}</td><td>$CAPACITY_DELTA</td></tr>
      <tr><td>Backup/Recovery</td><td>$BACKUP_SCORE</td><td>${PREVIOUS_BACKUP:-baseline}</td><td>$BACKUP_DELTA</td></tr>
      <tr><td>Performance</td><td>$PERFORMANCE_SCORE</td><td>${PREVIOUS_PERFORMANCE:-baseline}</td><td>$PERFORMANCE_DELTA</td></tr>
      <tr><td>Seguranca</td><td>$SECURITY_SCORE</td><td>${PREVIOUS_SECURITY:-baseline}</td><td>$SECURITY_DELTA</td></tr>
      <tr><td>Operacoes</td><td>$OPERATIONS_SCORE</td><td>${PREVIOUS_OPERATIONS:-baseline}</td><td>$OPERATIONS_DELTA</td></tr>
      <tr><td>Findings Criticos</td><td>$CRITICAL_COUNT</td><td>${PREVIOUS_CRITICAL:-baseline}</td><td>$CRITICAL_DELTA</td></tr>
      <tr><td>Findings Atencao</td><td>$WARNING_COUNT</td><td>${PREVIOUS_WARNING:-baseline}</td><td>$WARNING_DELTA</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Recorrencia dos Findings</h2>
    <p class="note">Classificacao baseada no historico local por severidade, check, runbook e mensagem. Ajuda a separar problema novo de item recorrente.</p>
    <table>
      <tr><th>Status</th><th>Ocorrencias Anteriores</th><th>Severidade</th><th>Check</th><th>Runbook</th><th>Resumo</th></tr>
EOF

if [ -s "$RECURRENCE_TMP" ]; then
  while IFS='|' read -r REC_STATUS HIST_COUNT SEVERITY CHECK RUNBOOK MESSAGE; do
    [ -n "$CHECK" ] || continue
    STATUS_CLASS="status-watch"
    [ "$REC_STATUS" = "NOVO" ] && STATUS_CLASS="status-new"
    [ "$REC_STATUS" = "RECORRENTE" ] && STATUS_CLASS="status-recurring"
    ESC_MESSAGE="$(printf '%s' "$MESSAGE" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td class="$STATUS_CLASS">$REC_STATUS</td><td>$HIST_COUNT</td><td>$SEVERITY</td><td>$(printf '%s' "$CHECK" | html_escape)</td><td>$(printf '%s' "$RUNBOOK" | html_escape)</td><td>$ESC_MESSAGE</td></tr>
EOF
  done < "$RECURRENCE_TMP"
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="6">Sem findings recorrentes nesta coleta.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Melhorias Detectadas</h2>
    <div class="grid">
      <div class="mini-card"><div class="mini-value">$QUERY_IMPROVEMENT_COUNT</div><div class="mini-title">Melhorias de Query</div></div>
      <div class="mini-card"><div class="mini-value">$INDEX_CANDIDATE_COUNT</div><div class="mini-title">Revisoes de Indice</div></div>
      <div class="mini-card"><div class="mini-value">$INDEX_RECOMMENDATION_COUNT</div><div class="mini-title">CREATE INDEX Sugeridos</div></div>
      <div class="mini-card"><div class="mini-value">$PROFILE_RISK_COUNT_HTML</div><div class="mini-title">Riscos de Profile</div></div>
      <div class="mini-card"><div class="mini-value">$COUNT</div><div class="mini-title">Findings Prioritarios</div></div>
    </div>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Inventario Operacional</h2>
    <table>
      <tr><th>Item</th><th>Valor</th><th>Leitura DBRE</th></tr>
      <tr><td>Database</td><td>$DB_NAME</td><td>Nome do banco coletado em v\$database</td></tr>
      <tr><td>Open Mode</td><td>$DB_OPEN_MODE</td><td>Banco deve estar READ WRITE para operacao normal primaria</td></tr>
      <tr><td>Role</td><td>$DB_ROLE</td><td>Papel operacional do banco</td></tr>
      <tr><td>Log Mode</td><td>$DB_LOG_MODE</td><td>ARCHIVELOG e esperado para recuperacao ponto-no-tempo</td></tr>
      <tr><td>Data de criacao</td><td>$DB_CREATED_INV</td><td>Data de criacao reportada por v\$database</td></tr>
      <tr><td>Instancia</td><td>$INSTANCE_NAME_INV</td><td>Status: $INSTANCE_STATUS_INV</td></tr>
      <tr><td>Ultimo startup</td><td>$INSTANCE_STARTUP_INV</td><td>Data/hora do ultimo startup da instancia</td></tr>
      <tr><td>Host</td><td>$INSTANCE_HOST_INV</td><td>Servidor onde a instancia respondeu</td></tr>
      <tr><td>Versao Oracle</td><td>$ORACLE_VERSION_INV</td><td>Versao reportada por v\$instance</td></tr>
      <tr><td>Processes simultaneos</td><td>$PROCESSES_CURRENT_INV / $PROCESSES_LIMIT_INV (${PROCESSES_PCT_INV}%)</td><td>Processos simultaneos atuais sobre o parametro processes; maximo observado nesta instancia: $PROCESSES_MAX_INV</td></tr>
      <tr><td>Sessions simultaneas</td><td>$SESSIONS_CURRENT_INV / $SESSIONS_LIMIT_INV (${SESSIONS_PCT_INV}%)</td><td>Sessoes simultaneas atuais sobre o parametro sessions; maximo observado nesta instancia: $SESSIONS_MAX_INV</td></tr>
      <tr><td>Objetos invalidos</td><td>$INVALID_OBJECTS_INV</td><td>Objetos invalidos fora de SYS/SYSTEM</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2 style="margin-top:0;color:#12395b;">Objetos Invalidos</h2>
    <p class="note">Objetos invalidos fora de SYS/SYSTEM. O comando sugerido recompila o objeto; se continuar invalido, consultar os erros em DBA_ERRORS e corrigir a dependencia, pacote, view, trigger ou objeto referenciado.</p>
EOF

if [ -f "$HEALTH_OUT" ] && grep -q '^INVALID_OBJECT_DETAIL|' "$HEALTH_OUT"; then
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <table>
      <colgroup>
        <col style="width:18%;">
        <col style="width:16%;">
        <col style="width:26%;">
        <col style="width:14%;">
        <col style="width:26%;">
      </colgroup>
      <tr><th>Schema</th><th>Tipo</th><th>Objeto</th><th>Ultimo DDL</th><th>Solucao Sugerida</th></tr>
EOF
  awk -F'|' '$1=="INVALID_OBJECT_DETAIL"{print $2 "|" $3 "|" $4 "|" $5}' "$HEALTH_OUT" | while IFS='|' read -r OBJ_OWNER OBJ_TYPE OBJ_NAME OBJ_LAST_DDL; do
    ESC_OWNER="$(printf '%s' "$OBJ_OWNER" | html_escape)"
    ESC_TYPE="$(printf '%s' "$OBJ_TYPE" | html_escape)"
    ESC_NAME="$(printf '%s' "$OBJ_NAME" | html_escape)"
    ESC_LAST_DDL="$(printf '%s' "$OBJ_LAST_DDL" | html_escape)"
    case "$OBJ_TYPE" in
      "PACKAGE BODY")
        FIX_SQL="ALTER PACKAGE $OBJ_OWNER.$OBJ_NAME COMPILE BODY;"
        ;;
      "PACKAGE")
        FIX_SQL="ALTER PACKAGE $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "VIEW")
        FIX_SQL="ALTER VIEW $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "TRIGGER")
        FIX_SQL="ALTER TRIGGER $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "PROCEDURE")
        FIX_SQL="ALTER PROCEDURE $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "FUNCTION")
        FIX_SQL="ALTER FUNCTION $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "MATERIALIZED VIEW")
        FIX_SQL="ALTER MATERIALIZED VIEW $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      "SYNONYM")
        FIX_SQL="ALTER SYNONYM $OBJ_OWNER.$OBJ_NAME COMPILE;"
        ;;
      *)
        FIX_SQL="EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => '$OBJ_OWNER', compile_all => false);"
        ;;
    esac
    ESC_FIX_SQL="$(printf '%s' "$FIX_SQL" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr>
        <td class="single-line" title="$ESC_OWNER">$ESC_OWNER</td>
        <td class="single-line" title="$ESC_TYPE">$ESC_TYPE</td>
        <td class="object-name" title="$ESC_NAME">$ESC_NAME</td>
        <td class="single-line" title="$ESC_LAST_DDL">$ESC_LAST_DDL</td>
        <td class="sql-cell">$ESC_FIX_SQL</td>
      </tr>
      <tr class="detail-row">
        <td colspan="5">
          <div class="detail-title">VALIDACAO SE CONTINUAR INVALIDO</div>
          <div class="detail-text sql-cell">select owner, name, type, line, position, text from dba_errors where owner = '$ESC_OWNER' and name = '$ESC_NAME' order by sequence;</div>
        </td>
      </tr>
EOF
  done
  cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <p class="note">Para recompilar um schema inteiro apos janela aprovada: EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => '&lt;SCHEMA&gt;', compile_all => false);</p>
EOF
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <p class="note">Nenhum objeto invalido fora de SYS/SYSTEM foi encontrado nesta coleta.</p>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
  </div>
  <div class="panel" style="background:#fff;border:1px solid #d9e2ec;padding:18px;margin-bottom:14px;">
    <h2 style="margin-top:0;color:#12395b;">Score Por Dominio</h2>
    <p class="note">Score DBRE ponderado: <strong>$WEIGHTED_SCORE/100 - $WEIGHTED_SCORE_LABEL</strong>. Pesos: disponibilidade 25%, backup 25%, capacidade 20%, performance 20%, seguranca 10%.</p>
    <table>
      <tr><th>Dominio</th><th>Score</th><th>Leitura DBRE</th></tr>
      <tr><td><strong>Availability</strong></td><td><strong>$AVAILABILITY_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#16803c;width:$AVAILABILITY_SCORE%;"></div></div></td><td>Instancia e listener</td></tr>
      <tr><td><strong>Capacity</strong></td><td><strong>$CAPACITY_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:$CAPACITY_SCORE%;"></div></div></td><td>Tablespaces e filesystems</td></tr>
      <tr><td><strong>Backup/Recovery</strong></td><td><strong>$BACKUP_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:$BACKUP_SCORE%;"></div></div></td><td>RMAN/Data Pump e prontidao de recuperacao</td></tr>
      <tr><td><strong>Performance</strong></td><td><strong>$PERFORMANCE_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:$PERFORMANCE_SCORE%;"></div></div></td><td>Top SQL e candidatos de indice</td></tr>
      <tr><td><strong>Security</strong></td><td><strong>$SECURITY_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:$SECURITY_SCORE%;"></div></div></td><td>Profiles e postura basica de seguranca</td></tr>
      <tr><td><strong>Operations</strong></td><td><strong>$OPERATIONS_SCORE</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:$OPERATIONS_SCORE%;"></div></div></td><td>Jobs, locks e alert log</td></tr>
    </table>
  </div>
  <div class="panel">
    <div class="grid">
      <div class="card"><div class="label">Findings</div><div class="value">$COUNT</div></div>
      <div class="card"><div class="label">Critical</div><div class="value critical">$CRITICAL_COUNT</div></div>
      <div class="card"><div class="label">Warning</div><div class="value warning">$WARNING_COUNT</div></div>
      <div class="card"><div class="label">Info</div><div class="value info">$INFO_COUNT</div></div>
    </div>
    <p class="note">Nenhuma acao corretiva foi executada automaticamente. Todos os comandos abaixo sao sugestoes e exigem aprovacao do DBA.</p>
  </div>
  <div class="panel">
    <h2>Tamanho do Banco de Dados</h2>
    <p class="note">Tamanho consolidado pelas tablespaces coletadas. A projecao de 12 meses usa o historico local do agente quando houver dados suficientes.</p>
    <div class="grid">
      <div class="mini-card"><div class="mini-value">${DATABASE_ALLOCATED_GB} GB</div><div class="mini-title">Alocado Atual</div></div>
      <div class="mini-card"><div class="mini-value">${DATABASE_USED_GB} GB</div><div class="mini-title">Usado Aproximado</div></div>
      <div class="mini-card"><div class="mini-value">${DATABASE_MAX_GB} GB</div><div class="mini-title">Maxsize Possivel</div></div>
      <div class="mini-card"><div class="mini-value">${DATABASE_FORECAST_12M_LABEL}</div><div class="mini-title">Possivel em 12 Meses</div></div>
      <div class="mini-card"><div class="mini-value">${DATABASE_GROWTH_PER_DAY_LABEL}</div><div class="mini-title">Crescimento Medio</div></div>
    </div>
    <div class="size-bar-track"><div class="size-bar-current" style="width:$(awk -v current="$DATABASE_ALLOCATED_GB" -v max="$DATABASE_MAX_GB" 'BEGIN{if(max<=0){print 0}else{pct=current/max*100;if(pct>100)pct=100;printf "%.2f", pct}}')%;"></div></div>
    <div class="note">Status da projecao: <strong>$DATABASE_FORECAST_STATUS</strong>. $DATABASE_FORECAST_NOTE Espaco efetivo livre atual: ${DATABASE_EFFECTIVE_FREE_GB} GB. Crescimento possivel por autoextend/maxsize: ${DATABASE_AUTOEXTEND_GROWTH_GB} GB.</div>
  </div>
  <div class="panel">
    <h2>Capacidade de Tablespaces</h2>
    <p class="note">Uso efetivo considera AUTOEXTEND/MAXSIZE. Uma tablespace pode estar alta no tamanho atual, mas saudavel se ainda puder crescer com seguranca no filesystem.</p>
    <div class="tablespace-chart">
EOF

if [ -f "$LATEST_DIR/tablespaces.out" ]; then
  awk -F'|' '$1=="TABLESPACE"{print}' "$LATEST_DIR/tablespaces.out" | head -20 | while IFS='|' read -r TYPE TS_NAME USED_PCT FREE_GB TOTAL_GB MAX_GB GROWTH_GB EFFECTIVE_FREE_GB EFFECTIVE_USED_PCT AUTOEXTEND_FILES TOTAL_FILES; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <div class="ts-row">
        <div class="ts-name">$(printf '%s' "$TS_NAME" | html_escape)</div>
        <div class="ts-bars">
          <div><span class="bar-label">Atual ${USED_PCT}%</span><span class="bar-track"><span class="bar-used" style="display:block;width:${USED_PCT}%;"></span></span></div>
          <div style="margin-top:5px;"><span class="bar-label">Efetivo ${EFFECTIVE_USED_PCT}%</span><span class="bar-track"><span class="bar-effective" style="display:block;width:${EFFECTIVE_USED_PCT}%;"></span></span></div>
        </div>
        <div class="ts-meta">Livre atual: <strong>$FREE_GB GB</strong><br>Tamanho: $TOTAL_GB GB | Max: $MAX_GB GB<br>Livre efetivo: <strong>$EFFECTIVE_FREE_GB GB</strong> | Autoextend: $AUTOEXTEND_FILES/$TOTAL_FILES</div>
      </div>
EOF
  done
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </div>
  </div>
  <div class="panel">
    <h2>Fragmentacao de Tablespaces</h2>
    <p class="note">Baseado em DBA_FREE_SPACE: quanto menor o maior bloco livre em relacao ao espaco livre total, maior a fragmentacao. Em tablespaces LMT/ASSM, validar padrao de extents, autoextend, crescimento e tipo de carga antes de qualquer acao.</p>
    <table>
      <tr><th>Tablespace</th><th>Extents Livres</th><th>Livre Total GB</th><th>Maior Bloco Livre GB</th><th>Fragmentacao</th><th>Risco</th></tr>
EOF

if [ -f "$TABLESPACE_FRAGMENTATION_OUT" ] && grep -q '^TABLESPACE_FRAGMENTATION|' "$TABLESPACE_FRAGMENTATION_OUT"; then
  awk -F'|' '$1=="TABLESPACE_FRAGMENTATION"{print}' "$TABLESPACE_FRAGMENTATION_OUT" | head -20 | while IFS='|' read -r TYPE TS_NAME FREE_CHUNKS TOTAL_FREE_GB LARGEST_FREE_GB FRAG_PCT FRAG_RISK; do
    ESC_TS="$(printf '%s' "$TS_NAME" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$ESC_TS</td><td>$FREE_CHUNKS</td><td>$TOTAL_FREE_GB</td><td>$LARGEST_FREE_GB</td><td><strong>${FRAG_PCT}%</strong><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#b7791f;width:${FRAG_PCT}%;"></div></div></td><td>$FRAG_RISK</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="6">Coleta de fragmentacao de tablespaces nao disponivel nesta execucao.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>ASH/AWR Light Sem Snapshot</h2>
    <p class="note">Leitura leve usando views dinamicas atuais. Nao substitui AWR/ASH oficial, mas ajuda a apontar esperas, sessoes ativas e SQLs com muitos child cursors.</p>
    <h3>Top Wait Events</h3>
    <table>
      <tr><th>Rank</th><th>Evento</th><th>Classe</th><th>Total Waits</th><th>Tempo Esperado(s)</th><th>Media(s)</th></tr>
EOF

if [ -f "$LATEST_DIR/performance_light.out" ] && grep -q '^WAIT_EVENT|' "$LATEST_DIR/performance_light.out"; then
  awk -F'|' '$1=="WAIT_EVENT"{print}' "$LATEST_DIR/performance_light.out" | while IFS='|' read -r TYPE RANK EVENT WAIT_CLASS TOTAL_WAITS TIME_WAITED AVG_WAIT; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td>$(printf '%s' "$EVENT" | html_escape)</td><td>$WAIT_CLASS</td><td>$TOTAL_WAITS</td><td>$TIME_WAITED</td><td>$AVG_WAIT</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="6">Coleta de wait events nao disponivel nesta execucao.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>Sessoes Ativas Por Modulo/Evento</h3>
    <table>
      <tr><th>Usuario</th><th>Modulo</th><th>Evento</th><th>Classe</th><th>Sessoes</th></tr>
EOF

if [ -f "$LATEST_DIR/performance_light.out" ] && grep -q '^ACTIVE_SESSION|' "$LATEST_DIR/performance_light.out"; then
  awk -F'|' '$1=="ACTIVE_SESSION"{print}' "$LATEST_DIR/performance_light.out" | head -20 | while IFS='|' read -r TYPE USERNAME MODULE EVENT WAIT_CLASS SESSIONS; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$(printf '%s' "$USERNAME" | html_escape)</td><td>$(printf '%s' "$MODULE" | html_escape)</td><td>$(printf '%s' "$EVENT" | html_escape)</td><td>$WAIT_CLASS</td><td>$SESSIONS</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="5">Nenhuma sessao ativa agrupada no momento da coleta ou evidencia indisponivel.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>SQLs Com Muitos Child Cursors</h3>
    <table>
      <tr><th>SQL ID</th><th>Child Cursors</th><th>Execucoes</th><th>Buffer/Exec</th><th>Elapsed/Exec(s)</th><th>Leitura</th></tr>
EOF

if [ -f "$LATEST_DIR/performance_light.out" ] && grep -q '^SQL_CHILD_CURSOR|' "$LATEST_DIR/performance_light.out"; then
  awk -F'|' '$1=="SQL_CHILD_CURSOR"{print}' "$LATEST_DIR/performance_light.out" | while IFS='|' read -r TYPE SQL_ID CHILD_COUNT EXECS BUFFER_EXEC ELAPSED_EXEC; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$SQL_ID</td><td>$CHILD_COUNT</td><td>$EXECS</td><td>$BUFFER_EXEC</td><td>$ELAPSED_EXEC</td><td>Validar bind mismatch, estatisticas, adaptive cursor sharing e invalidacoes.</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="6">Nenhum SQL com excesso de child cursors foi listado.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Saude de Estatisticas</h2>
    <p class="note">Lista tabelas e indices com estatisticas ausentes, antigas ou stale. Validar janela, volatilidade e politica de DBMS_STATS antes de coletar.</p>
    <h3>Tabelas Com Estatisticas Pendentes</h3>
    <table>
      <tr><th>Owner</th><th>Tabela</th><th>Last Analyzed</th><th>Stale</th><th>Rows</th><th>MB</th><th>Acao</th></tr>
EOF

if [ -f "$LATEST_DIR/stats_health.out" ] && grep -q '^STALE_TABLE_STATS|' "$LATEST_DIR/stats_health.out"; then
  awk -F'|' '$1=="STALE_TABLE_STATS"{print}' "$LATEST_DIR/stats_health.out" | head -20 | while IFS='|' read -r TYPE OWNER TABLE_NAME LAST_ANALYZED STALE NUM_ROWS MB; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$OWNER</td><td class="object-name" title="$(printf '%s' "$TABLE_NAME" | html_escape)">$(printf '%s' "$TABLE_NAME" | html_escape)</td><td>$LAST_ANALYZED</td><td>$STALE</td><td>$NUM_ROWS</td><td>$MB</td><td>Planejar DBMS_STATS.GATHER_TABLE_STATS se aplicavel.</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="7">Nenhuma tabela com estatistica pendente foi listada.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>Indices Com Estatisticas Pendentes</h3>
    <table>
      <tr><th>Owner</th><th>Indice</th><th>Tabela</th><th>Last Analyzed</th><th>Stale</th><th>MB</th><th>Acao</th></tr>
EOF

if [ -f "$LATEST_DIR/stats_health.out" ] && grep -q '^STALE_INDEX_STATS|' "$LATEST_DIR/stats_health.out"; then
  awk -F'|' '$1=="STALE_INDEX_STATS"{print}' "$LATEST_DIR/stats_health.out" | head -20 | while IFS='|' read -r TYPE OWNER INDEX_NAME TABLE_NAME LAST_ANALYZED STALE MB; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$OWNER</td><td class="index-name" title="$(printf '%s' "$INDEX_NAME" | html_escape)">$(printf '%s' "$INDEX_NAME" | html_escape)</td><td class="object-name" title="$(printf '%s' "$TABLE_NAME" | html_escape)">$(printf '%s' "$TABLE_NAME" | html_escape)</td><td>$LAST_ANALYZED</td><td>$STALE</td><td>$MB</td><td>Revisar junto com estatisticas da tabela.</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="7">Nenhum indice com estatistica pendente foi listado.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Crescimento e Distribuicao de Segmentos</h2>
    <p class="note">Visao de consumo por schema e maiores segmentos para orientar capacidade, particionamento, limpeza e arquivamento.</p>
    <h3>Top Schemas Por Tamanho</h3>
    <table>
      <tr><th>Rank</th><th>Schema</th><th>Tamanho GB</th><th>% do Total</th><th>Grafico</th></tr>
EOF

if [ -f "$LATEST_DIR/segment_growth.out" ] && grep -q '^SCHEMA_SIZE|' "$LATEST_DIR/segment_growth.out"; then
  awk -F'|' '$1=="SCHEMA_SIZE"{print}' "$LATEST_DIR/segment_growth.out" | while IFS='|' read -r TYPE RANK OWNER SIZE_GB PCT_TOTAL; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td>$OWNER</td><td>$SIZE_GB</td><td>$PCT_TOTAL%</td><td><div style="background:#e5e7eb;height:10px;border-radius:999px;overflow:hidden;"><div style="height:10px;background:#1f4e79;width:${PCT_TOTAL}%;"></div></div></td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="5">Coleta de tamanho por schema nao disponivel.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>Maiores Segmentos</h3>
    <table>
      <tr><th>Rank</th><th>Owner</th><th>Segmento</th><th>Tipo</th><th>Tablespace</th><th>GB</th></tr>
EOF

if [ -f "$LATEST_DIR/segment_growth.out" ] && grep -q '^SEGMENT_SIZE|' "$LATEST_DIR/segment_growth.out"; then
  awk -F'|' '$1=="SEGMENT_SIZE"{print}' "$LATEST_DIR/segment_growth.out" | head -20 | while IFS='|' read -r TYPE RANK OWNER SEGMENT_NAME SEGMENT_TYPE TABLESPACE_NAME SIZE_GB; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td>$OWNER</td><td class="object-name" title="$(printf '%s' "$SEGMENT_NAME" | html_escape)">$(printf '%s' "$SEGMENT_NAME" | html_escape)</td><td>$SEGMENT_TYPE</td><td>$TABLESPACE_NAME</td><td>$SIZE_GB</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="6">Coleta de maiores segmentos nao disponivel.</td></tr>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Priority Findings</h2>
    <table>
      <tr><th>Severidade</th><th>Check</th><th>Resumo</th><th>Runbook</th></tr>
EOF

while IFS='|' read -r SEVERITY CHECK RUNBOOK MESSAGE; do
  [ -n "$CHECK" ] || continue
  ESC_MESSAGE="$(printf '%s' "$MESSAGE" | html_escape)"
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr>
        <td><span class="badge $SEVERITY">$(printf '%s' "$SEVERITY" | tr '[:lower:]' '[:upper:]')</span></td>
        <td>$(printf '%s' "$CHECK" | html_escape)</td>
        <td>$ESC_MESSAGE</td>
        <td>$(printf '%s' "$RUNBOOK" | html_escape)</td>
      </tr>
EOF
done < "$TMP_ITEMS"

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Comandos Sugeridos Para Aprovacao</h2>
EOF

COMMAND_BLOCKS_TMP="$LATEST_DIR/.command_blocks.tmp"
awk '
  /^COMANDO:/ {waiting=1; block=""; next}
  waiting && /^-+$/ {capture=1; waiting=0; next}
  capture && /^-+$/ {print "__DBRE_COMMAND_BLOCK_BEGIN__"; printf "%s", block; print "__DBRE_COMMAND_BLOCK_END__"; capture=0; next}
  capture {block=block $0 "\n"}
' "$ACTION_PLAN" > "$COMMAND_BLOCKS_TMP"

COMMAND_BLOCK_COUNT="$(awk '/^__DBRE_COMMAND_BLOCK_BEGIN__$/ {count++} END {print count+0}' "$COMMAND_BLOCKS_TMP")"
if [ "$COMMAND_BLOCK_COUNT" -eq 0 ]; then
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <p class="note">Nenhum comando SQL foi sugerido nesta execucao. Os itens de performance permanecem como recomendacoes de analise e validacao DBA.</p>
EOF
else
  awk '
    /^__DBRE_COMMAND_BLOCK_BEGIN__$/ {capture=1; block=""; next}
    /^__DBRE_COMMAND_BLOCK_END__$/ {printf "%s%c", block, 0; capture=0; next}
    capture {block=block $0 "\n"}
  ' "$COMMAND_BLOCKS_TMP" | while IFS= read -r -d '' SQL_BLOCK; do
  [ -n "$SQL_BLOCK" ] || continue
  ESC_SQL="$(printf '%s' "$SQL_BLOCK" | html_escape)"
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <pre class="command-block" style="background:#f8fafc;color:#111827;border:1px solid #cbd5e1;padding:14px;border-radius:6px;overflow:auto;white-space:pre-wrap;font-family:Consolas,'Courier New',monospace;font-size:13px;line-height:1.45;margin:12px 0;">$ESC_SQL</pre>
EOF
  done
fi
rm -f "$COMMAND_BLOCKS_TMP"

cat >> "$ACTION_PLAN_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Checklist de Aprovacao DBA</h2>
    <ul class="checklist">
      <li>Backup RMAN/Data Pump valido confirmado antes da mudanca.</li>
      <li>Janela operacional aprovada para comandos DDL ou recompilacao.</li>
      <li>Impacto em DML, locks, aplicacao e integracoes revisado.</li>
      <li>Plano de rollback definido quando aplicavel.</li>
      <li>Evidencias antes/depois registradas no chamado.</li>
      <li>Arquivo SQL de sugestoes revisado pelo analista antes de qualquer execucao.</li>
    </ul>
    <p class="note">Arquivo SQL gerado para analise: <strong>output/latest/suggested_commands.sql</strong>. Ele e enviado em e-mail separado somente para o analista configurado em EMAIL_ANALISTA.</p>
  </div>
  <div class="panel">
    <h2>Top SQL por Custo</h2>
    <table>
      <tr><th>Tipo</th><th>Rank</th><th>SQL ID</th><th>Exec</th><th>Elapsed(s)</th><th>CPU(s)</th><th>Buffers</th><th>Schema</th></tr>
EOF

if [ -f "$LATEST_DIR/top_sql.out" ]; then
  awk -F'|' '$1 ~ /^TOPSQL_/ {print}' "$LATEST_DIR/top_sql.out" | head -20 | while IFS='|' read -r TYPE RANK SQL_ID EXEC ELAPSED CPU BUFFERS DISK SCHEMA SQL_TEXT; do
    ESC_SQL_TEXT="$(printf '%s' "$SQL_TEXT" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$TYPE</td><td>$RANK</td><td>$SQL_ID</td><td>$EXEC</td><td>$ELAPSED</td><td>$CPU</td><td>$BUFFERS</td><td>$(printf '%s' "$SCHEMA" | html_escape)</td></tr>
      <tr class="detail-row"><td colspan="8"><div class="detail-title">SQL</div><div class="detail-text sql-cell">$ESC_SQL_TEXT</div></td></tr>
EOF
  done
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <p class="note">Recomendacao: analisar plano de execucao/AWR antes de qualquer alteracao. Alto custo nao implica automaticamente criacao de indice.</p>
  </div>
  <div class="panel">
    <h2>Melhorias Recomendadas Para Queries</h2>
    <p class="note">As analises abaixo ja foram executadas pelo coletor. O relatorio mostra somente evidencias e melhorias sugeridas, sem pedir execucao manual de SELECT.</p>
    <table>
      <tr><th>Severidade</th><th>Categoria</th><th>SQL ID</th><th>Schema</th><th>Evidencia Coletada</th><th>Melhoria Recomendada</th></tr>
EOF

if [ -f "$LATEST_DIR/query_recommendations.out" ]; then
  awk -F'|' '$1=="QUERY_REC"{ if (!seen[$2 "|" $4]++) print $2 "|" $3 "|" $4 "|" $5 "|" $6 "|" $7 "|" $8 }' "$LATEST_DIR/query_recommendations.out" | head -30 | while IFS='|' read -r SQL_ID SCHEMA CATEGORY SEVERITY EVIDENCE RECOMMENDATION SQL_TEXT; do
    [ -n "$SQL_ID" ] || continue
    ESC_SCHEMA="$(printf '%s' "$SCHEMA" | html_escape)"
    ESC_CATEGORY="$(printf '%s' "$CATEGORY" | html_escape)"
    ESC_EVIDENCE="$(printf '%s' "$EVIDENCE" | html_escape)"
    ESC_RECOMMENDATION="$(printf '%s' "$RECOMMENDATION" | html_escape)"
    ESC_SQL_TEXT="$(printf '%s' "$SQL_TEXT" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td><span class="badge $SEVERITY">$(printf '%s' "$SEVERITY" | tr '[:lower:]' '[:upper:]')</span></td><td>$ESC_CATEGORY</td><td>$SQL_ID</td><td>$ESC_SCHEMA</td><td>$ESC_EVIDENCE</td><td>$ESC_RECOMMENDATION</td></tr>
      <tr class="detail-row"><td colspan="6"><div class="detail-title">Amostra SQL</div><div class="detail-text sql-cell">$ESC_SQL_TEXT</div></td></tr>
EOF
  done
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <p class="note">Categorias: PLSQL_COST, HIGH_BUFFER_PER_EXEC, HIGH_ELAPSED_PER_EXEC, HIGH_EXECUTIONS, FULL_SCAN_REVIEW e MULTIPLE_CHILD_CURSORS.</p>
  </div>
  <div class="panel">
    <h2>Revisao de Indices</h2>
    <p class="note">O agente ja verificou v\$sql_plan/v\$sql e lista objetos com FULL TABLE ACCESS frequente. Isto e uma recomendacao de revisao, nao ordem automatica de CREATE INDEX.</p>
    <table>
      <colgroup>
        <col style="width:6%;">
        <col style="width:10%;">
        <col style="width:20%;">
        <col style="width:13%;">
        <col style="width:12%;">
        <col style="width:10%;">
        <col style="width:15%;">
        <col style="width:14%;">
      </colgroup>
      <tr><th>Rank</th><th>Owner</th><th>Objeto</th><th>Operacao</th><th>SQL ID</th><th>Exec</th><th>Buffers</th><th>Disk Reads</th></tr>
EOF

if [ -f "$LATEST_DIR/index_candidates.out" ]; then
  awk -F'|' '$1=="INDEX_CANDIDATE"{print}' "$LATEST_DIR/index_candidates.out" | while IFS='|' read -r TYPE RANK OWNER OBJECT OP SQL_ID EXEC BUFFERS DISK; do
    ESC_OWNER="$(printf '%s' "$OWNER" | html_escape)"
    ESC_OBJECT="$(printf '%s' "$OBJECT" | html_escape)"
    ESC_OP="$(printf '%s' "$OP" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td>$ESC_OWNER</td><td class="object-name" title="$ESC_OBJECT">$ESC_OBJECT</td><td>$ESC_OP</td><td>$SQL_ID</td><td>$EXEC</td><td>$BUFFERS</td><td>$DISK</td></tr>
      <tr class="detail-row"><td colspan="8"><div class="detail-title">Melhoria recomendada</div><div class="detail-text">Validar seletividade dos predicados e indices existentes. Criar indice somente se o full scan nao for esperado e houver ganho sem impacto relevante em DML.</div></td></tr>
EOF
  done
fi

if [ -f "$LATEST_DIR/index_recommendations.out" ] && grep -q '^INDEX_RECOMMENDATION|' "$LATEST_DIR/index_recommendations.out"; then
  cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>CREATE INDEX Sugerido Para Padroes Agregados</h3>
    <p class="note">Comandos agregados por tabela/lista de colunas. O agente filtra indices validos e visiveis com a mesma lista inicial, mas a aprovacao ainda exige validar seletividade, estatisticas, indices existentes e impacto em DML.</p>
    <table>
      <colgroup>
        <col style="width:6%;">
        <col style="width:18%;">
        <col style="width:8%;">
        <col style="width:8%;">
        <col style="width:14%;">
        <col style="width:18%;">
        <col style="width:28%;">
      </colgroup>
      <tr><th>Rank</th><th>Objeto</th><th>Risco</th><th>Score</th><th>SQL ID(s)</th><th>Colunas Inferidas</th><th>Evidencia</th></tr>
EOF
  awk -F'|' '$1=="INDEX_RECOMMENDATION"{print}' "$LATEST_DIR/index_recommendations.out" | while IFS='|' read -r TYPE RANK OWNER OBJECT SQL_ID EXEC BUFFERS DISK COLS CREATE_SQL EVIDENCE; do
    ESC_OBJECT="$(printf '%s.%s' "$OWNER" "$OBJECT" | html_escape)"
    ESC_COLS="$(printf '%s' "$COLS" | html_escape)"
    ESC_EVIDENCE="$(printf '%s Exec=%s Buffers=%s Disk=%s. %s' "$EVIDENCE" "$EXEC" "$BUFFERS" "$DISK" | html_escape)"
    RISK_LEVEL="$(printf '%s\n' "$EVIDENCE" | sed -n 's/^Risco \([^:]*\):.*/\1/p')"
    [ -n "$RISK_LEVEL" ] || RISK_LEVEL="REVISAO"
    RISK_CLASS="info"
    [ "$RISK_LEVEL" = "ALTO" ] && RISK_CLASS="warning"
    [ "$RISK_LEVEL" = "MEDIO" ] && RISK_CLASS="info"
    RISK_SCORE="50"
    [ "$RISK_LEVEL" = "ALTO" ] && RISK_SCORE="90"
    [ "$RISK_LEVEL" = "MEDIO" ] && RISK_SCORE="70"
    SQL_COUNT_HINT="$(printf '%s\n' "$EVIDENCE" | sed -n 's/.* \([0-9][0-9]*\) SQL_ID.*/\1/p')"
    [ -n "$SQL_COUNT_HINT" ] || SQL_COUNT_HINT="1"
    if [ "$SQL_COUNT_HINT" -gt 20 ] && [ "$RISK_SCORE" -lt 95 ]; then
      RISK_SCORE=$((RISK_SCORE + 5))
    fi
    COLS_IN="$(printf '%s' "$COLS" | sed "s/, /','/g")"
    VALIDATION_SQL="$(cat <<EOF
select i.owner, i.index_name, i.status, i.visibility,
       listagg(ic.column_name, ', ') within group (order by ic.column_position) columns
from dba_indexes i
join dba_ind_columns ic
  on ic.index_owner = i.owner
 and ic.index_name = i.index_name
 and ic.table_owner = i.table_owner
 and ic.table_name = i.table_name
where i.table_owner = '$OWNER'
  and i.table_name = '$OBJECT'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = '$OWNER'
  and table_name = '$OBJECT'
  and column_name in ('$COLS_IN')
order by column_name;
EOF
)"
    ESC_VALIDATION_SQL="$(printf '%s' "$VALIDATION_SQL" | html_escape)"
    ESC_CREATE_SQL="$(printf '%s' "$CREATE_SQL" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td class="object-name" title="$ESC_OBJECT">$ESC_OBJECT</td><td><span class="badge $RISK_CLASS">$RISK_LEVEL</span></td><td><strong>$RISK_SCORE</strong></td><td>$SQL_ID</td><td>$ESC_COLS</td><td>$ESC_EVIDENCE</td></tr>
      <tr class="detail-row"><td colspan="7"><div class="detail-title">Validacao</div><pre class="command-block" style="background:#f8fafc;color:#111827;border:1px solid #cbd5e1;padding:14px;border-radius:6px;overflow:auto;white-space:pre-wrap;font-family:Consolas,'Courier New',monospace;font-size:13px;line-height:1.45;margin:8px 0;">$ESC_VALIDATION_SQL</pre><div class="detail-title">Comando SQL</div><pre class="command-block" style="background:#f8fafc;color:#111827;border:1px solid #cbd5e1;padding:14px;border-radius:6px;overflow:auto;white-space:pre-wrap;font-family:Consolas,'Courier New',monospace;font-size:13px;line-height:1.45;margin:8px 0;">$ESC_CREATE_SQL</pre></td></tr>
EOF
  done
  if grep -q '^INDEX_EXISTING|' "$LATEST_DIR/index_recommendations.out"; then
    cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>Indices Existentes Nas Tabelas Recomendadas</h3>
    <p class="note">Contexto para evitar indice redundante. A ausencia de indice com a mesma lista inicial nao elimina a necessidade de revisar indices parecidos.</p>
    <table>
      <colgroup>
        <col style="width:6%;">
        <col style="width:24%;">
        <col style="width:10%;">
        <col style="width:10%;">
        <col style="width:10%;">
        <col style="width:12%;">
        <col style="width:12%;">
        <col style="width:16%;">
      </colgroup>
      <tr><th>Rank</th><th>Indice</th><th>Unicidade</th><th>Status</th><th>Visibilidade</th><th>Distinct Keys</th><th>Clustering Factor</th><th>Colunas</th></tr>
EOF
    awk -F'|' '$1=="INDEX_EXISTING"{print}' "$LATEST_DIR/index_recommendations.out" | while IFS='|' read -r TYPE RANK IDX_OWNER OBJECT INDEX_NAME UNIQUENESS STATUS VISIBILITY DISTINCT_KEYS CLUSTERING_FACTOR INDEX_COLS; do
      ESC_INDEX="$(printf '%s.%s' "$IDX_OWNER" "$INDEX_NAME" | html_escape)"
      ESC_COLS="$(printf '%s' "$INDEX_COLS" | html_escape)"
      cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$RANK</td><td class="index-name" title="$ESC_INDEX">$ESC_INDEX</td><td>$UNIQUENESS</td><td>$STATUS</td><td>$VISIBILITY</td><td>$DISTINCT_KEYS</td><td>$CLUSTERING_FACTOR</td><td>$ESC_COLS</td></tr>
EOF
    done
  fi
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Profiles e Seguranca</h2>
    <p class="note">A consulta de profiles ja foi executada pelo coletor. Esta secao mostra somente riscos detectados e comandos reais quando aplicaveis.</p>
EOF

PROFILE_RISK_FILE="$LATEST_DIR/profiles.out"
if [ -f "$PROFILE_RISK_FILE" ] && grep -q '^PROFILE_RISK|' "$PROFILE_RISK_FILE"; then
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <h3>Riscos Detectados em Profiles</h3>
    <table>
      <colgroup>
        <col style="width:18%;">
        <col style="width:24%;">
        <col style="width:14%;">
        <col style="width:44%;">
      </colgroup>
      <tr><th>Profile</th><th>Parametro</th><th>Valor Atual</th><th>Leitura DBRE</th></tr>
EOF
  awk -F'|' '$1=="PROFILE_RISK"{print $2 "|" $3 "|" $4}' "$PROFILE_RISK_FILE" | sort -u | while IFS='|' read -r PROFILE RESOURCE_NAME LIMIT_VALUE; do
    ESC_PROFILE="$(printf '%s' "$PROFILE" | html_escape)"
    ESC_RESOURCE="$(printf '%s' "$RESOURCE_NAME" | html_escape)"
    ESC_LIMIT="$(printf '%s' "$LIMIT_VALUE" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$ESC_PROFILE</td><td>$ESC_RESOURCE</td><td>$ESC_LIMIT</td><td class="single-line" title="Parametro fora da politica recomendada. Validar impacto antes de alterar.">Parametro fora da politica recomendada. Validar impacto antes de alterar.</td></tr>
EOF
  done
  cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
EOF

  PROFILE_COMMANDS="$(awk -F'|' '
    $1=="PROFILE_RISK" {
      target=""
      if ($3=="FAILED_LOGIN_ATTEMPTS") target="10"
      else if ($3=="PASSWORD_LIFE_TIME") target="180"
      else if ($3=="PASSWORD_LOCK_TIME") target="1"
      else if ($3=="PASSWORD_GRACE_TIME") target="7"
      else if ($3=="PASSWORD_REUSE_TIME") target="365"
      else if ($3=="PASSWORD_REUSE_MAX") target="10"
      if (target != "") print "ALTER PROFILE " $2 " LIMIT " $3 " " target ";"
    }
  ' "$PROFILE_RISK_FILE" | sort -u)"
  if [ -n "$PROFILE_COMMANDS" ]; then
    ESC_PROFILE_COMMANDS="$(printf '%s' "$PROFILE_COMMANDS" | html_escape)"
    cat >> "$ACTION_PLAN_HTML" <<EOF
    <h3>Comandos Sugeridos Para Profiles Detectados</h3>
    <p class="note">Comandos com nomes reais de profile. Aplicar somente apos confirmar usuarios afetados e regra de seguranca aprovada.</p>
    <pre class="command-block" style="background:#f8fafc;color:#111827;border:1px solid #cbd5e1;padding:14px;border-radius:6px;overflow:auto;white-space:pre-wrap;font-family:Consolas,'Courier New',monospace;font-size:13px;line-height:1.45;margin:12px 0;">$ESC_PROFILE_COMMANDS</pre>
EOF
  fi
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
    <p class="note">Nenhum PROFILE_RISK foi detectado nesta coleta. A consulta acima fica como evidencia de auditoria.</p>
EOF
fi

cat >> "$ACTION_PLAN_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Alert Log e RMAN</h2>
    <p class="note">Alert log, RMAN e Data Pump ja foram avaliados pelo coletor. Alertas de rede/cliente, como TNS de desconexao intermitente, sao ignorados; entram somente erros ORA relevantes do servidor de banco.</p>
    <table>
      <colgroup>
        <col style="width:16%;">
        <col style="width:42%;">
        <col style="width:42%;">
      </colgroup>
      <tr><th>Area</th><th>Leitura DBRE</th><th>Melhoria Esperada</th></tr>
      <tr><td>Alert Log</td><td class="single-line" title="Somente ORA relevantes do servidor de banco sao consolidados como finding.">Somente ORA relevantes do servidor de banco sao consolidados como finding.</td><td class="single-line" title="Tratar ORA criticos recorrentes pela causa raiz antes de crescimento operacional.">Tratar ORA criticos recorrentes pela causa raiz antes de crescimento operacional.</td></tr>
      <tr><td>RMAN</td><td class="single-line" title="Ultimo backup COMPLETED: $RMAN_LAST_SUCCESS_TIME_HTML | Idade DB: ${RMAN_DB_AGE_HTML}h | Status ruins 7d: $RMAN_RECENT_BAD_STATUS_COUNT_HTML">Ultimo backup COMPLETED: $RMAN_LAST_SUCCESS_TIME_HTML | Idade DB: ${RMAN_DB_AGE_HTML}h | Status ruins 7d: $RMAN_RECENT_BAD_STATUS_COUNT_HTML</td><td class="single-line" title="Manter status COMPLETED sem warnings/errors e executar RESTORE DATABASE VALIDATE periodicamente.">Manter status COMPLETED sem warnings/errors e executar RESTORE DATABASE VALIDATE periodicamente.</td></tr>
      <tr><td>Data Pump</td><td class="single-line" title="Status do log: $DATAPUMP_LOG_STATUS_HTML | Ultimo valido checado: $DATAPUMP_LOG_TIME_HTML | Dump: ${DATAPUMP_DUMP_AGE_HTML}h | Log: ${DATAPUMP_LOG_AGE_HTML}h | $DATAPUMP_LOG_PATH_HTML">Status do log: $DATAPUMP_LOG_STATUS_HTML | Ultimo valido checado: $DATAPUMP_LOG_TIME_HTML | Dump: ${DATAPUMP_DUMP_AGE_HTML}h | Log: ${DATAPUMP_LOG_AGE_HTML}h</td><td class="single-line" title="Manter log com mensagem de conclusao com sucesso e sem erros ORA/UDE/EXP/IMP.">Manter log com mensagem de conclusao com sucesso e sem erros ORA/UDE/EXP/IMP.</td></tr>
    </table>
    <h3>Detalhe RMAN Por Tipo</h3>
    <table>
      <tr><th>Tipo</th><th>Ultimo Fim</th><th>Status</th><th>Idade(h)</th><th>Leitura DBRE</th></tr>
EOF

if [ -f "$LATEST_DIR/rman_status.out" ] && grep -q '^RMAN_LAST_BY_TYPE|' "$LATEST_DIR/rman_status.out"; then
  awk -F'|' '$1=="RMAN_LAST_BY_TYPE"{print}' "$LATEST_DIR/rman_status.out" | while IFS='|' read -r TYPE OBJECT_TYPE LAST_END STATUS AGE_HOURS; do
    cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td>$OBJECT_TYPE</td><td>$LAST_END</td><td>$STATUS</td><td>$AGE_HOURS</td><td>Validar se o tipo faz parte da politica de recuperacao.</td></tr>
EOF
  done
else
  cat >> "$ACTION_PLAN_HTML" <<EOF
      <tr><td colspan="5">Detalhe por tipo RMAN nao disponivel nesta execucao.</td></tr>
EOF
fi

RMAN_VALIDATE_LINE="$(awk -F'|' '$1=="RMAN_RESTORE_VALIDATE"{print $2 "|" $3 "|" $4; exit}' "$LATEST_DIR/rman_status.out" 2>/dev/null)"
[ -n "$RMAN_VALIDATE_LINE" ] || RMAN_VALIDATE_LINE="N/A|N/A|999999"
RMAN_VALIDATE_TIME="$(printf '%s' "$RMAN_VALIDATE_LINE" | awk -F'|' '{print $1}')"
RMAN_VALIDATE_STATUS="$(printf '%s' "$RMAN_VALIDATE_LINE" | awk -F'|' '{print $2}')"
RMAN_VALIDATE_AGE="$(printf '%s' "$RMAN_VALIDATE_LINE" | awk -F'|' '{print $3}')"

cat >> "$ACTION_PLAN_HTML" <<EOF
    </table>
    <h3>Validacao de Restore RMAN</h3>
    <table>
      <tr><th>Ultimo RESTORE/VALIDATE</th><th>Status</th><th>Idade(h)</th><th>Recomendacao</th></tr>
      <tr><td>$RMAN_VALIDATE_TIME</td><td>$RMAN_VALIDATE_STATUS</td><td>$RMAN_VALIDATE_AGE</td><td>Programar RESTORE DATABASE VALIDATE periodico para confirmar recuperabilidade.</td></tr>
    </table>
  </div>
  <div class="signature">$SIGNATURE_LOGO_HTML</div>
</div>
</body>
</html>
EOF

cat > "$CLIENT_REPORT_HTML" <<EOF
<!doctype html>
<html lang="pt-br">
<head>
<meta charset="utf-8">
<style>
body { margin:0; padding:0; background:#f3f6f8; color:#1f2933; font-family:Arial,Helvetica,sans-serif; font-size:14px; }
.wrap { width:calc(100% - 32px); margin:0 auto; padding:16px; box-sizing:border-box; }
.header { background:#12395b; color:#fff; padding:22px 24px; border-radius:8px 8px 0 0; }
.header h1 { margin:0 0 8px 0; font-size:24px; }
.brand { display:table; width:100%; }
.brand-text { display:table-cell; vertical-align:middle; }
.brand-logo { display:table-cell; width:240px; text-align:right; vertical-align:middle; }
.brand-logo img { max-width:220px; max-height:74px; background:#fff; border-radius:6px; padding:8px; }
.signature { background:#fff; border:1px solid #d9e2ec; padding:14px 18px; margin-bottom:14px; text-align:right; }
.signature img { max-width:220px; max-height:70px; }
.meta { color:#d9e8f5; font-size:13px; }
.panel { background:#fff; border:1px solid #d9e2ec; padding:18px; margin-bottom:14px; overflow:hidden; }
.score-box { border-left:8px solid $SCORE_COLOR; background:#fff; padding:22px; }
.score-number { font-size:48px; font-weight:bold; color:$SCORE_COLOR; }
.pill { display:inline-block; background:$SCORE_BG; color:$SCORE_COLOR; border:1px solid $SCORE_COLOR; border-radius:999px; padding:6px 12px; font-weight:bold; font-size:12px; }
.grid { display:table; width:100%; border-spacing:10px; margin:8px -10px; }
.card { display:table-cell; background:#f8fafc; border:1px solid #d9e2ec; padding:12px; border-radius:6px; width:20%; }
.value { font-size:22px; font-weight:bold; color:#12395b; }
.label { color:#52606d; font-size:12px; font-weight:bold; }
table { width:100%; border-collapse:collapse; margin-top:10px; table-layout:fixed; }
th, td { border:1px solid #d9e2ec; padding:8px; text-align:left; vertical-align:top; }
th { background:#eef4f8; color:#12395b; }
.status { display:inline-block; border-radius:999px; padding:5px 9px; color:#fff; font-size:11px; font-weight:bold; }
.ok { background:#16803c; }
.warning { background:#b7791f; }
.critical { background:#b42318; }
.note { color:#52606d; font-size:12px; line-height:1.45; }
.bar-track { display:inline-block; width:calc(100% - 120px); height:12px; background:#e5e7eb; border-radius:999px; overflow:hidden; vertical-align:middle; }
.bar-used { display:block; height:12px; background:#b7791f; border-radius:999px; }
.bar-effective { display:block; height:12px; background:#1f4e79; border-radius:999px; }
.bar-label { display:inline-block; width:92px; color:#52606d; font-size:11px; }
.disk-row { display:table; width:100%; border-bottom:1px solid #d9e2ec; padding:10px 0; }
.disk-name { display:table-cell; width:260px; font-weight:bold; color:#12395b; vertical-align:middle; }
.disk-bars { display:table-cell; vertical-align:middle; }
.disk-meta { display:table-cell; width:300px; font-size:12px; color:#334e68; vertical-align:middle; padding-left:14px; }
.bar-free { display:block; height:12px; background:#16803c; border-radius:999px; }
.bar-table { display:block; height:12px; background:#1f4e79; border-radius:999px; }
.ts-row { display:table; width:100%; border-bottom:1px solid #d9e2ec; padding:10px 0; }
.ts-name { display:table-cell; width:180px; font-weight:bold; color:#12395b; vertical-align:middle; }
.ts-bars { display:table-cell; vertical-align:middle; }
.ts-meta { display:table-cell; width:260px; font-size:12px; color:#334e68; vertical-align:middle; padding-left:14px; }
.nowrap { white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
.muted { color:#52606d; }
.small { font-size:12px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="header">
    <div class="brand">
      <div class="brand-text">
        <h1>Relatorio Executivo Oracle DBRE</h1>
        <div class="meta">Cliente: $CLIENT | Ambiente: $ENVIRONMENT | Host: $HOST | SID: $SID | Execucao: $RUN_ID</div>
      </div>
      <div class="brand-logo">$CLIENT_LOGO_HTML</div>
    </div>
  </div>
  <div class="panel score-box">
    <div class="score-number">$OVERALL_SCORE/100</div>
    <div><span class="pill">$SCORE_LABEL</span> <span class="note">Tendencia: <strong>$TREND_TEXT</strong></span></div>
    <p>Este relatorio apresenta uma visao executiva do ambiente Oracle, com foco em disponibilidade, capacidade, backup, performance, seguranca e operacao.</p>
  </div>
  <div class="panel">
    <h2>Resumo Executivo</h2>
    <p><strong>Status:</strong> $EXEC_SUMMARY_STATUS</p>
    <p><strong>Principais frentes:</strong> $QUERY_IMPROVEMENT_COUNT melhoria(s) de query, $INDEX_RECOMMENDATION_COUNT recomendacao(oes) de indice para avaliacao DBA, $PROFILE_RISK_COUNT_HTML risco(s) de profile, $CRITICAL_COUNT critico(s), $WARNING_COUNT atencao.</p>
    <p><strong>Ganho potencial estimado:</strong> $POTENTIAL_GAIN_LOW% a $POTENTIAL_GAIN_HIGH% nos SQLs priorizados apos validacao tecnica. Foram identificados $QUERY_IMPROVEMENT_SQLS SQL(s) para melhoria e $INDEX_RECOMMENDATION_COUNT recomendacao(oes) de indice, impactando $INDEX_RECOMMENDATION_EXECS execucao(oes) e $INDEX_RECOMMENDATION_BUFFERS buffer gets nas evidencias coletadas.</p>
    <p class="note">Nenhuma acao corretiva foi executada automaticamente. Itens tecnicos e comandos ficam restritos ao analista DBA.</p>
  </div>
  <div class="panel">
    <h2>Evolucao Desde o Ultimo Relatorio</h2>
    <p class="note">Comparativo automatico entre esta coleta e o relatorio anterior salvo pelo agente. Quando a quantidade atual cai, significa que a pendencia melhorou, foi corrigida ou deixou de aparecer como evidencia.</p>
    <table>
      <tr><th>Indicador</th><th>Anterior</th><th>Atual</th><th>Resultado</th></tr>
      <tr><td>Score geral</td><td>${PREVIOUS_IMPROVEMENT_SCORE:-baseline}</td><td>$OVERALL_SCORE</td><td>$SCORE_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Score performance</td><td>${PREVIOUS_IMPROVEMENT_PERFORMANCE:-baseline}</td><td>$PERFORMANCE_SCORE</td><td>$PERFORMANCE_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Melhorias de query pendentes</td><td>${PREVIOUS_QUERY_IMPROVEMENTS:-baseline}</td><td>$QUERY_IMPROVEMENT_COUNT</td><td>$QUERY_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Recomendacoes de indice pendentes</td><td>${PREVIOUS_INDEX_RECOMMENDATIONS:-baseline}</td><td>$INDEX_RECOMMENDATION_COUNT</td><td>$INDEX_RECOMMENDATION_DELTA_TEXT</td></tr>
      <tr><td>Riscos de profile</td><td>${PREVIOUS_PROFILE_RISKS:-baseline}</td><td>$PROFILE_RISK_COUNT_HTML</td><td>$PROFILE_RISK_DELTA_TEXT</td></tr>
      <tr><td>Findings criticos</td><td>${PREVIOUS_IMPROVEMENT_CRITICAL:-baseline}</td><td>$CRITICAL_COUNT</td><td>$CRITICAL_IMPROVEMENT_DELTA_TEXT</td></tr>
      <tr><td>Findings de atencao</td><td>${PREVIOUS_IMPROVEMENT_WARNING:-baseline}</td><td>$WARNING_COUNT</td><td>$WARNING_IMPROVEMENT_DELTA_TEXT</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2>Indicadores</h2>
    <div class="grid">
      <div class="card"><div class="value">$AVAILABILITY_SCORE</div><div class="label">Disponibilidade</div></div>
      <div class="card"><div class="value">$CAPACITY_SCORE</div><div class="label">Capacidade</div></div>
      <div class="card"><div class="value">$BACKUP_SCORE</div><div class="label">Backup</div></div>
      <div class="card"><div class="value">$PERFORMANCE_SCORE</div><div class="label">Performance</div></div>
      <div class="card"><div class="value">$SECURITY_SCORE</div><div class="label">Seguranca</div></div>
    </div>
  </div>
  <div class="panel">
    <h2>Plataforma e Versao Oracle</h2>
    <table>
      <tr><th>Item</th><th>Informacao</th><th>Leitura Executiva</th></tr>
      <tr><td>Sistema Operacional</td><td>$OS_INFO_HTML</td><td>Base Linux onde o SGBD esta hospedado.</td></tr>
      <tr><td>Versao Oracle</td><td>$ORACLE_VERSION_INV</td><td>Existem versoes Oracle mais recentes. Recomenda-se avaliar roadmap de upgrade conforme suporte, certificacao da aplicacao e janela de mudanca.</td></tr>
      <tr><td>Instancia</td><td>$INSTANCE_NAME_INV</td><td>Status atual: $INSTANCE_STATUS_INV</td></tr>
      <tr><td>Data de criacao</td><td>$DB_CREATED_INV</td><td>Data de criacao do banco de dados.</td></tr>
      <tr><td>Ultimo startup</td><td>$INSTANCE_STARTUP_INV</td><td>Data/hora da ultima inicializacao da instancia.</td></tr>
      <tr><td>Modo Archive</td><td>$DB_LOG_MODE</td><td>ARCHIVELOG indica preparo para recuperacao ponto-no-tempo quando a politica de backup esta adequada.</td></tr>
      <tr><td>Objetos Invalidos</td><td>$INVALID_OBJECTS_INV</td><td>Quando houver objetos invalidos, informar o suporte da aplicacao para validacao funcional, especialmente objetos com sufixos OLD/DEV.</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2>Recursos de SO e SGBD</h2>
    <div class="grid">
      <div class="card"><div class="value">$OS_CPU_COUNT_HTML</div><div class="label">CPU(s) SO</div></div>
      <div class="card"><div class="value">$OS_MEM_TOTAL_MB_HTML MB</div><div class="label">Memoria Total SO</div></div>
      <div class="card"><div class="value">$OS_MEM_USED_MB_HTML MB</div><div class="label">Memoria Usada SO</div></div>
      <div class="card"><div class="value">$OS_MEM_AVAILABLE_MB_HTML MB</div><div class="label">Memoria Livre SO</div></div>
    </div>
    <table>
      <tr><th>Parametro Oracle</th><th>Valor Alocado</th><th>Leitura</th></tr>
      <tr><td>SGA_TARGET</td><td>${ORACLE_SGA_TARGET_MB_HTML} MB</td><td>Memoria alvo para SGA.</td></tr>
      <tr><td>SGA_MAX_SIZE</td><td>${ORACLE_SGA_MAX_SIZE_MB_HTML} MB</td><td>Limite maximo configurado para SGA.</td></tr>
      <tr><td>PGA_AGGREGATE_TARGET</td><td>${ORACLE_PGA_TARGET_MB_HTML} MB</td><td>Memoria alvo para PGA.</td></tr>
      <tr><td>MEMORY_TARGET</td><td>${ORACLE_MEMORY_TARGET_MB_HTML} MB</td><td>Memoria automatica total quando AMM esta habilitado.</td></tr>
    </table>
    <p class="note">CPU: $OS_CPU_MODEL_HTML</p>
    <table>
      <tr><th>Recurso Oracle</th><th>Uso Simultaneo Atual</th><th>Maximo Observado</th><th>Parametro</th><th>Uso %</th></tr>
      <tr><td>Processes</td><td>$PROCESSES_CURRENT_INV</td><td>$PROCESSES_MAX_INV</td><td>$PROCESSES_LIMIT_INV</td><td><strong>${PROCESSES_PCT_INV}%</strong><div class="bar-track" style="width:100%;"><span class="bar-used" style="width:${PROCESSES_PCT_INV}%;"></span></div></td></tr>
      <tr><td>Sessions</td><td>$SESSIONS_CURRENT_INV</td><td>$SESSIONS_MAX_INV</td><td>$SESSIONS_LIMIT_INV</td><td><strong>${SESSIONS_PCT_INV}%</strong><div class="bar-track" style="width:100%;"><span class="bar-used" style="width:${SESSIONS_PCT_INV}%;"></span></div></td></tr>
    </table>
  </div>
  <div class="panel">
    <h2>Semaforo Operacional</h2>
    <table>
      <tr><th>Area</th><th>Status</th><th>Leitura</th></tr>
      <tr><td>Banco</td><td><span class="status $DB_CLASS">$DB_LABEL</span></td><td>Instancia e abertura do banco</td></tr>
      <tr><td>Listener</td><td><span class="status $LISTENER_CLASS">$LISTENER_LABEL</span></td><td>Conectividade basica</td></tr>
      <tr><td>RMAN (Backup Fisico)</td><td><span class="status $RMAN_CLASS">$RMAN_LABEL</span></td><td>Ultimo backup valido: $RMAN_LAST_SUCCESS_TIME_HTML</td></tr>
      <tr><td>Data Pump (Backup Logico)</td><td><span class="status $DATAPUMP_CLASS">$DATAPUMP_LABEL</span></td><td>Status do ultimo log: $DATAPUMP_LOG_STATUS_HTML | Ultimo backup valido checado: $DATAPUMP_LOG_TIME_HTML</td></tr>
      <tr><td>Capacidade</td><td><span class="status $CAPACITY_CLASS">$CAPACITY_LABEL</span></td><td>Tablespaces e filesystems</td></tr>
      <tr><td>Performance</td><td><span class="status $PERFORMANCE_CLASS">$PERFORMANCE_LABEL</span></td><td>Top SQL e oportunidades de otimizacao</td></tr>
      <tr><td>Seguranca</td><td><span class="status $SECURITY_CLASS">$SECURITY_LABEL</span></td><td>Profiles e politicas basicas</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2>Tamanho do Banco e Projecao</h2>
    <div class="grid">
      <div class="card"><div class="value">${DATABASE_ALLOCATED_GB} GB</div><div class="label">Alocado Atual</div></div>
      <div class="card"><div class="value">${DATABASE_USED_GB} GB</div><div class="label">Usado Aproximado</div></div>
      <div class="card"><div class="value">${DATABASE_MAX_GB} GB</div><div class="label">Maxsize Possivel</div></div>
      <div class="card"><div class="value">${DATABASE_FORECAST_12M_LABEL}</div><div class="label">Possivel em 12 Meses</div></div>
    </div>
    <p class="note">Status da projecao: <strong>$DATABASE_FORECAST_STATUS</strong>. $DATABASE_FORECAST_NOTE</p>
  </div>
  <div class="panel">
    <h2>Top 10 Maiores Tabelas</h2>
    <p class="note">Tabelas com maior volume alocado em DBA_SEGMENTS, excluindo schemas internos padrao.</p>
EOF

if [ -f "$TOP_TABLES_OUT" ] && grep -q '^TOP_TABLE|' "$TOP_TABLES_OUT"; then
  TOP_TABLE_MAX_GB="$(awk -F'|' '$1=="TOP_TABLE"{if($6>max)max=$6} END{print max+0}' "$TOP_TABLES_OUT")"
  awk -F'|' '$1=="TOP_TABLE"{print}' "$TOP_TABLES_OUT" | while IFS='|' read -r TYPE RANK_NO OWNER TABLE_NAME TABLESPACE_NAME SIZE_GB PCT_TOTAL; do
    ESC_TABLE="$(printf '%s.%s' "$OWNER" "$TABLE_NAME" | html_escape)"
    ESC_TS="$(printf '%s' "$TABLESPACE_NAME" | html_escape)"
    BAR_WIDTH="$(awk -v size="$SIZE_GB" -v max="$TOP_TABLE_MAX_GB" 'BEGIN{if(max<=0){print 0}else{pct=size/max*100;if(pct>100)pct=100;printf "%.2f", pct}}')"
    cat >> "$CLIENT_REPORT_HTML" <<EOF
    <div class="disk-row">
      <div class="disk-name" title="$ESC_TABLE">$RANK_NO. $ESC_TABLE<br><span class="small muted">$ESC_TS</span></div>
      <div class="disk-bars">
        <div><span class="bar-label">${SIZE_GB} GB</span><span class="bar-track"><span class="bar-table" style="width:${BAR_WIDTH}%;"></span></span></div>
      </div>
      <div class="disk-meta">Participacao no top: <strong>${PCT_TOTAL}%</strong><br>Tablespace: <strong>$ESC_TS</strong></div>
    </div>
EOF
  done
else
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    <p>Coleta de maiores tabelas nao disponivel nesta execucao.</p>
EOF
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Oportunidades de Performance</h2>
    <div class="grid">
      <div class="card"><div class="value">$QUERY_IMPROVEMENT_SQLS</div><div class="label">SQLs Para Melhoria</div></div>
      <div class="card"><div class="value">$INDEX_RECOMMENDATION_COUNT</div><div class="label">Indices Para Avaliacao</div></div>
      <div class="card"><div class="value">$POTENTIAL_GAIN_LOW-$POTENTIAL_GAIN_HIGH%</div><div class="label">Ganho Estimado</div></div>
      <div class="card"><div class="value">$INDEX_RECOMMENDATION_EXECS</div><div class="label">Execucoes Impactadas</div></div>
      <div class="card"><div class="value">$INDEX_RECOMMENDATION_BUFFERS</div><div class="label">Buffer Gets</div></div>
    </div>
    <p class="note">Os percentuais representam potencial de ganho nos SQLs priorizados, condicionado a teste, seletividade, estatisticas, impacto em DML e aprovacao em janela.</p>
  </div>
  <div class="panel">
    <h2>Capacidade de Tablespaces</h2>
    <p class="note">Uso efetivo considera AUTOEXTEND/MAXSIZE.</p>
EOF

if [ -f "$LATEST_DIR/tablespaces.out" ]; then
  awk -F'|' '$1=="TABLESPACE"{print}' "$LATEST_DIR/tablespaces.out" | head -8 | while IFS='|' read -r TYPE TS_NAME USED_PCT FREE_GB TOTAL_GB MAX_GB GROWTH_GB EFFECTIVE_FREE_GB EFFECTIVE_USED_PCT AUTOEXTEND_FILES TOTAL_FILES; do
    cat >> "$CLIENT_REPORT_HTML" <<EOF
    <div class="ts-row">
      <div class="ts-name">$(printf '%s' "$TS_NAME" | html_escape)</div>
      <div class="ts-bars">
        <div><span class="bar-label">Atual ${USED_PCT}%</span><span class="bar-track"><span class="bar-used" style="width:${USED_PCT}%;"></span></span></div>
        <div style="margin-top:5px;"><span class="bar-label">Efetivo ${EFFECTIVE_USED_PCT}%</span><span class="bar-track"><span class="bar-effective" style="width:${EFFECTIVE_USED_PCT}%;"></span></span></div>
      </div>
      <div class="ts-meta">Livre atual: <strong>$FREE_GB GB</strong><br>Livre efetivo: <strong>$EFFECTIVE_FREE_GB GB</strong></div>
    </div>
EOF
  done
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Objetos Invalidos</h2>
    <p class="note">Objetos invalidos podem indicar dependencias antigas ou de desenvolvimento, especialmente quando possuem sufixos OLD/DEV. O cliente deve informar somente o suporte da aplicacao para validacao funcional e saneamento desses objetos.</p>
EOF

if [ -f "$HEALTH_OUT" ] && grep -q '^INVALID_OBJECT_DETAIL|' "$HEALTH_OUT"; then
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    <table>
      <tr><th>Schema</th><th>Tipo</th><th>Objeto</th><th>Ultimo DDL</th><th>Orientacao</th></tr>
EOF
  awk -F'|' '$1=="INVALID_OBJECT_DETAIL"{print $2 "|" $3 "|" $4 "|" $5}' "$HEALTH_OUT" | head -15 | while IFS='|' read -r OBJ_OWNER OBJ_TYPE OBJ_NAME OBJ_LAST_DDL; do
    ESC_OWNER="$(printf '%s' "$OBJ_OWNER" | html_escape)"
    ESC_TYPE="$(printf '%s' "$OBJ_TYPE" | html_escape)"
    ESC_NAME="$(printf '%s' "$OBJ_NAME" | html_escape)"
    ESC_DDL="$(printf '%s' "$OBJ_LAST_DDL" | html_escape)"
    cat >> "$CLIENT_REPORT_HTML" <<EOF
      <tr><td>$ESC_OWNER</td><td>$ESC_TYPE</td><td class="nowrap" title="$ESC_NAME">$ESC_NAME</td><td>$ESC_DDL</td><td>Acionar somente o suporte da aplicacao para validar objeto OLD/DEV e necessidade de saneamento.</td></tr>
EOF
  done
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    </table>
EOF
else
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    <p>Nenhum objeto invalido fora de SYS/SYSTEM foi encontrado nesta coleta.</p>
EOF
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Discos do SO</h2>
    <p class="note">Espaco utilizado e livre por filesystem no servidor Linux. A barra laranja indica uso atual; a verde indica espaco livre.</p>
EOF

if [ -f "$LATEST_DIR/filesystems.out" ]; then
  awk -F'|' '$1=="FILESYSTEM"{printf "%s|%s|%.2f|%.2f|%.2f|%s\n", $2, $7, $3/1048576, $4/1048576, $5/1048576, $6}' "$LATEST_DIR/filesystems.out" | while IFS='|' read -r FS_NAME FS_MOUNT FS_SIZE_GB FS_USED_GB FS_FREE_GB FS_USED_PCT; do
    ESC_FS="$(printf '%s' "$FS_NAME" | html_escape)"
    ESC_MOUNT="$(printf '%s' "$FS_MOUNT" | html_escape)"
    FS_FREE_PCT="$(awk -v used="$FS_USED_PCT" 'BEGIN{free=100-used;if(free<0)free=0;if(free>100)free=100;printf "%.0f", free}')"
    cat >> "$CLIENT_REPORT_HTML" <<EOF
    <div class="disk-row">
      <div class="disk-name" title="$ESC_FS">$ESC_FS<br><span class="small muted">$ESC_MOUNT</span></div>
      <div class="disk-bars">
        <div><span class="bar-label">Uso ${FS_USED_PCT}%</span><span class="bar-track"><span class="bar-used" style="width:${FS_USED_PCT}%;"></span></span></div>
        <div style="margin-top:5px;"><span class="bar-label">Livre ${FS_FREE_PCT}%</span><span class="bar-track"><span class="bar-free" style="width:${FS_FREE_PCT}%;"></span></span></div>
      </div>
      <div class="disk-meta">Tamanho: <strong>$FS_SIZE_GB GB</strong><br>Usado: <strong>$FS_USED_GB GB</strong><br>Livre: <strong>$FS_FREE_GB GB</strong></div>
    </div>
EOF
  done
else
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    <p>Coleta de filesystems nao disponivel nesta execucao.</p>
EOF
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
  </div>
  <div class="panel">
    <h2>Proximos Passos</h2>
    <ul>
      <li>Analista DBA revisa evidencias tecnicas separadamente antes de qualquer mudanca.</li>
      <li>Alteracoes dependem de aprovacao, janela e validacao de impacto.</li>
      <li>Acompanhar recorrencias e tendencia nas proximas execucoes.</li>
    </ul>
  </div>
  <div class="signature">$SIGNATURE_LOGO_HTML</div>
</div>
</body>
</html>
EOF

REPORT_ARCHIVE_ROOT="$ROOT_DIR/output/reports"
CLIENT_REPORT_ARCHIVE_DIR="$REPORT_ARCHIVE_ROOT/cliente"
ANALYST_REPORT_ARCHIVE_DIR="$REPORT_ARCHIVE_ROOT/analista"
SQL_ARCHIVE_DIR="$REPORT_ARCHIVE_ROOT/sql"
mkdir -p "$CLIENT_REPORT_ARCHIVE_DIR" "$ANALYST_REPORT_ARCHIVE_DIR" "$SQL_ARCHIVE_DIR"

ARCHIVE_BASENAME="${HOST}_${SID}_${RUN_ID}"
CLIENT_REPORT_ARCHIVE="$CLIENT_REPORT_ARCHIVE_DIR/client_report_${ARCHIVE_BASENAME}.html"
ACTION_PLAN_HTML_ARCHIVE="$ANALYST_REPORT_ARCHIVE_DIR/action_plan_${ARCHIVE_BASENAME}.html"
SUGGESTED_SQL_ARCHIVE="$SQL_ARCHIVE_DIR/suggested_commands_${ARCHIVE_BASENAME}.sql"

cp "$CLIENT_REPORT_HTML" "$CLIENT_REPORT_ARCHIVE"
cp "$ACTION_PLAN_HTML" "$ACTION_PLAN_HTML_ARCHIVE"
cp "$SUGGESTED_SQL" "$SUGGESTED_SQL_ARCHIVE"

find "$CLIENT_REPORT_ARCHIVE_DIR" "$ANALYST_REPORT_ARCHIVE_DIR" "$SQL_ARCHIVE_DIR" -type f -mtime +60 -exec rm -f {} \; 2>/dev/null || true

cat > "$DASHBOARD_HTML" <<EOF
<!doctype html>
<html lang="pt-br">
<head>
<meta charset="utf-8">
<title>Oracle DBRE Dashboard</title>
<style>
body { margin:0; padding:20px; font-family:Arial,Helvetica,sans-serif; background:#f3f6f8; color:#102a43; }
h1 { color:#12395b; margin-top:0; }
.panel { background:#fff; border:1px solid #d9e2ec; padding:16px; margin-bottom:14px; }
table { width:100%; border-collapse:collapse; }
th, td { border:1px solid #d9e2ec; padding:8px; text-align:left; }
th { background:#eef4f8; color:#12395b; }
.score { font-size:32px; font-weight:bold; color:$SCORE_COLOR; }
</style>
</head>
<body>
<h1>Oracle DBRE Dashboard</h1>
<div class="panel">
  <div>Client: <strong>$CLIENT</strong> | Environment: <strong>$ENVIRONMENT</strong> | Host: <strong>$HOST</strong> | SID: <strong>$SID</strong></div>
  <div>Ultima execucao: <strong>$RUN_ID</strong></div>
  <div class="score">Score atual: $OVERALL_SCORE/100</div>
</div>
<div class="panel">
  <h2>Ultimas Execucoes</h2>
  <table>
    <tr><th>Coletado em UTC</th><th>Overall</th><th>Availability</th><th>Capacity</th><th>Backup</th><th>Performance</th><th>Security</th><th>Operations</th><th>Critical</th><th>Warning</th></tr>
EOF

if [ -f "$HISTORY_FILE" ]; then
  tail -10 "$HISTORY_FILE" | awk -F',' '$1!="collected_at"{print}' | while IFS=',' read -r H_DATE H_HOST H_SID H_OVERALL H_AVAIL H_CAP H_BACKUP H_PERF H_SEC H_OPS H_CRIT H_WARN H_INFO; do
    cat >> "$DASHBOARD_HTML" <<EOF
    <tr><td>$H_DATE</td><td>$H_OVERALL</td><td>$H_AVAIL</td><td>$H_CAP</td><td>$H_BACKUP</td><td>$H_PERF</td><td>$H_SEC</td><td>$H_OPS</td><td>$H_CRIT</td><td>$H_WARN</td></tr>
EOF
  done
fi

cat >> "$DASHBOARD_HTML" <<EOF
  </table>
</div>
<div class="panel">
  <h2>Artefatos da Ultima Execucao</h2>
  <ul>
    <li>output/latest/action_plan.html</li>
    <li>output/latest/client_report.html</li>
    <li>output/latest/suggested_commands.sql</li>
    <li>output/reports/cliente/$(basename "$CLIENT_REPORT_ARCHIVE")</li>
    <li>output/reports/analista/$(basename "$ACTION_PLAN_HTML_ARCHIVE")</li>
    <li>output/reports/sql/$(basename "$SUGGESTED_SQL_ARCHIVE")</li>
    <li>output/latest/rag_context.md</li>
    <li>output/latest/dbre_evidence_${RUN_ID}.tgz</li>
  </ul>
</div>
</body>
</html>
EOF

if command -v tar >/dev/null 2>&1; then
  (
    cd "$LATEST_DIR" &&
    tar -czf "$EVIDENCE_PACKAGE" \
      client_report.html \
      action_plan.html \
      action_plan.md \
      recommendations.json \
      findings.json \
      metrics.json \
      health_score.json \
      suggested_commands.sql \
      rag_context.md \
      rag_context.json \
      performance_light.out \
      stats_health.out \
      segment_growth.out \
      tablespace_fragmentation.out \
      rman_status.out \
      2>/dev/null || true
  )
fi

rm -f "$TMP_ITEMS" "$PRIORITY_ACTIONS_TMP" "$CURRENT_FINDINGS_TMP" "$RECURRENCE_TMP"
echo "Wrote $RECOMMENDATIONS_JSON"
echo "Wrote $ACTION_PLAN"
echo "Wrote $ACTION_PLAN_HTML"
echo "Wrote $CLIENT_REPORT_HTML"
echo "Wrote $SUGGESTED_SQL"
echo "Wrote $CLIENT_REPORT_ARCHIVE"
echo "Wrote $ACTION_PLAN_HTML_ARCHIVE"
echo "Wrote $SUGGESTED_SQL_ARCHIVE"
[ -f "$DASHBOARD_HTML" ] && echo "Wrote $DASHBOARD_HTML"
[ -f "$EVIDENCE_PACKAGE" ] && echo "Wrote $EVIDENCE_PACKAGE"

SUBJECT="Oracle DBRE Relatorio Executivo - $ENVIRONMENT - $HOST - $SID - run: $RUN_ID"
EMAIL_BODY="$LATEST_DIR/action_plan_email.txt"
{
  echo "Oracle DBRE Action Plan"
  echo
  echo "Client: $CLIENT"
  echo "Environment: $ENVIRONMENT"
  echo "Host: $HOST"
  echo "SID: $SID"
  echo "Run ID: $RUN_ID"
  echo "Findings: $COUNT"
  echo
  echo "No corrective action was executed automatically."
  echo "This client version is executive and does not include SQL commands."
  echo
  echo "============================================================"
  echo
  echo "See attached client_report.html."
} > "$EMAIL_BODY"

if [ "$SEND_ACTION_PLAN_EMAIL" = "true" ] && [ "$MAIL_MODE" = "sendmail" ] && [ -x "$SENDMAIL" ]; then
  BOUNDARY="DBRE_BOUNDARY_${RUN_ID}_$$"
  {
    echo "To: $EMAIL_ALERTA"
    echo "From: $EMAIL_FROM"
    echo "Subject: $SUBJECT"
    echo "MIME-Version: 1.0"
    echo "Content-Type: multipart/mixed; boundary=\"$BOUNDARY\""
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: text/html; charset=UTF-8"
    echo "Content-Transfer-Encoding: 8bit"
    echo
    cat "$CLIENT_REPORT_HTML"
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: text/html; name=\"$(basename "$CLIENT_REPORT_ARCHIVE")\""
    echo "Content-Disposition: attachment; filename=\"$(basename "$CLIENT_REPORT_ARCHIVE")\""
    echo "Content-Transfer-Encoding: base64"
    echo
    base64 "$CLIENT_REPORT_ARCHIVE"
    echo
    echo "--$BOUNDARY--"
  } | "$SENDMAIL" -t
  echo "Sent executive client report email to $EMAIL_ALERTA with HTML attachment"
elif [ "$SEND_ACTION_PLAN_EMAIL" = "true" ] && [ "$MAIL_MODE" = "sendEmail" ] && [ -x "$SENDEMAIL_PL" ]; then
  if [ -z "$SMTP_PASS" ] || [ "$SMTP_PASS" = "CHANGE_ME" ]; then
    echo "Action plan email not sent. Set SMTP_PASS in $CONFIG_FILE"
  else
    "$SENDEMAIL_PL" \
      -f "$EMAIL_FROM" \
      -t "$EMAIL_ALERTA" \
      -u "$SUBJECT" \
      -m "Oracle DBRE Relatorio Executivo gerado com sucesso. Cliente: $CLIENT | Ambiente: $ENVIRONMENT | Host: $HOST | SID: $SID | Run ID: $RUN_ID. O relatorio executivo HTML segue em anexo." \
      -a "$CLIENT_REPORT_ARCHIVE" \
      -s "$SMTP_SERVER" \
      -xu "$SMTP_USER" \
      -xp "$SMTP_PASS" \
      -o "tls=$SMTP_TLS"
    RC=$?
    if [ "$RC" -eq 0 ]; then
      echo "Sent executive client report email to $EMAIL_ALERTA via sendEmail.pl with simple text message and HTML attachment"
    else
      echo "sendEmail.pl failed with rc=$RC"
      exit "$RC"
    fi
  fi
elif [ "$SEND_ACTION_PLAN_EMAIL" = "true" ]; then
  echo "Action plan email not sent. Check MAIL_MODE=$MAIL_MODE, SENDMAIL=$SENDMAIL, SENDEMAIL_PL=$SENDEMAIL_PL"
fi

SQL_COMMAND_COUNT="$(awk '/^(CREATE INDEX|ALTER PROFILE|ALTER PACKAGE|ALTER VIEW|ALTER TRIGGER|ALTER PROCEDURE|ALTER FUNCTION|ALTER MATERIALIZED VIEW|ALTER SYNONYM|EXEC DBMS_UTILITY)/ {c++} END{print c+0}' "$SUGGESTED_SQL" 2>/dev/null)"
[ -n "$SQL_COMMAND_COUNT" ] || SQL_COMMAND_COUNT="0"
if [ "$SEND_ANALYST_SQL_EMAIL" = "true" ] && [ "$SQL_COMMAND_COUNT" -gt 0 ]; then
  SQL_SUBJECT="Oracle DBRE SQL sugerido - $ENVIRONMENT - $HOST - $SID - run: $RUN_ID - comandos: $SQL_COMMAND_COUNT"
  if [ "$MAIL_MODE" = "sendmail" ] && [ -x "$SENDMAIL" ]; then
    BOUNDARY="DBRE_SQL_BOUNDARY_${RUN_ID}_$$"
    {
      echo "To: $EMAIL_ANALISTA"
      echo "From: $EMAIL_FROM"
      echo "Subject: $SQL_SUBJECT"
      echo "MIME-Version: 1.0"
      echo "Content-Type: multipart/mixed; boundary=\"$BOUNDARY\""
      echo
      echo "--$BOUNDARY"
      echo "Content-Type: text/plain; charset=UTF-8"
      echo
      echo "Arquivo SQL com comandos sugeridos pelo Oracle DBRE Agent."
      echo "Nenhum comando foi executado automaticamente."
      echo "Revisar e aprovar antes de qualquer execucao."
      echo "Relatorio HTML tambem segue em anexo para contexto da analise."
      echo
      echo "--$BOUNDARY"
      echo "Content-Type: text/html; name=\"$(basename "$ACTION_PLAN_HTML_ARCHIVE")\""
      echo "Content-Disposition: attachment; filename=\"$(basename "$ACTION_PLAN_HTML_ARCHIVE")\""
      echo "Content-Transfer-Encoding: base64"
      echo
      base64 "$ACTION_PLAN_HTML_ARCHIVE"
      echo
      echo "--$BOUNDARY"
      echo "Content-Type: text/plain; name=\"$(basename "$SUGGESTED_SQL_ARCHIVE")\""
      echo "Content-Disposition: attachment; filename=\"$(basename "$SUGGESTED_SQL_ARCHIVE")\""
      echo "Content-Transfer-Encoding: base64"
      echo
      base64 "$SUGGESTED_SQL_ARCHIVE"
      echo
      echo "--$BOUNDARY--"
    } | "$SENDMAIL" -t
    echo "Sent suggested SQL email to analyst $EMAIL_ANALISTA"
  elif [ "$MAIL_MODE" = "sendEmail" ] && [ -x "$SENDEMAIL_PL" ]; then
    if [ -z "$SMTP_PASS" ] || [ "$SMTP_PASS" = "CHANGE_ME" ]; then
      echo "Suggested SQL email not sent. Set SMTP_PASS in $CONFIG_FILE"
    else
      "$SENDEMAIL_PL" \
        -f "$EMAIL_FROM" \
        -t "$EMAIL_ANALISTA" \
        -u "$SQL_SUBJECT" \
        -m "Arquivo SQL com comandos sugeridos pelo Oracle DBRE Agent e relatorio HTML em anexo. Nenhum comando foi executado automaticamente. Revisar e aprovar antes de qualquer execucao. Run ID: $RUN_ID." \
        -a "$ACTION_PLAN_HTML_ARCHIVE" "$SUGGESTED_SQL_ARCHIVE" \
        -s "$SMTP_SERVER" \
        -xu "$SMTP_USER" \
        -xp "$SMTP_PASS" \
        -o "tls=$SMTP_TLS"
      RC=$?
      if [ "$RC" -eq 0 ]; then
        echo "Sent suggested SQL email to analyst $EMAIL_ANALISTA via sendEmail.pl"
      else
        echo "sendEmail.pl for suggested SQL failed with rc=$RC"
      fi
    fi
  else
    echo "Suggested SQL email not sent. Check MAIL_MODE=$MAIL_MODE, EMAIL_ANALISTA=$EMAIL_ANALISTA"
  fi
else
  echo "Suggested SQL analyst email skipped. SEND_ANALYST_SQL_EMAIL=$SEND_ANALYST_SQL_EMAIL, SQL_COMMAND_COUNT=$SQL_COMMAND_COUNT"
fi
