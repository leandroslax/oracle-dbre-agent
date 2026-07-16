#!/bin/bash

set -u

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG_DIR="$ROOT_DIR/config"
mkdir -p "$CONFIG_DIR"

CLIENTE="${CLIENTE:-CLIENTE_AJUSTAR}"
AMBIENTE="${AMBIENTE:-PRE-PRODUCAO}"
EMAIL_ALERTA="${EMAIL_ALERTA:-dba@slax.com.br}"

hostname_short() {
  hostname 2>/dev/null | cut -d. -f1
}

detect_sid_from_pmon() {
  ps -ef 2>/dev/null |
    awk '/[o]ra_pmon_/ { sub(/^.*ora_pmon_/,"",$0); print $1 }' |
    grep -Ev '^(ASM|APX|MGMTDB|\+ASM)' |
    head -1
}

detect_oracle_home_from_oratab() {
  SID="$1"
  if [ -r /etc/oratab ] && [ -n "$SID" ]; then
    awk -F: -v sid="$SID" '$1 == sid { print $2; exit }' /etc/oratab
  fi
}

detect_oracle_home_from_process() {
  SID="$1"
  if [ -n "$SID" ]; then
    PMON_PID="$(ps -ef 2>/dev/null | awk -v sid="ora_pmon_$SID" '$0 ~ sid && $0 !~ /awk/ { print $2; exit }')"
    if [ -n "$PMON_PID" ] && [ -e "/proc/$PMON_PID/exe" ]; then
      EXE="$(readlink "/proc/$PMON_PID/exe" 2>/dev/null)"
      case "$EXE" in
        */bin/oracle) dirname "$(dirname "$EXE")" ;;
      esac
    fi
  fi
}

run_sql_value() {
  SQLPLUS="$1"
  SID="$2"
  HOME_DIR="$3"
  SQL_TEXT="$4"
  TMP_SQL="/tmp/dbre_discover_$$.sql"
  TMP_OUT="/tmp/dbre_discover_$$.out"

  export ORACLE_SID="$SID"
  export ORACLE_HOME="$HOME_DIR"
  export PATH="$ORACLE_HOME/bin:$PATH"
  export NLS_LANG="${NLS_LANG:-AMERICAN_AMERICA.AL32UTF8}"

  {
    echo "set pages 0 feedback off heading off verify off echo off trimspool on lines 32767"
    echo "prompt __DBRE_VALUE_BEGIN__"
    echo "$SQL_TEXT"
    echo "prompt __DBRE_VALUE_END__"
    echo "exit"
  } > "$TMP_SQL"

  "$SQLPLUS" -S "/ as sysdba" @"$TMP_SQL" > "$TMP_OUT" 2>/dev/null
  awk '
    /__DBRE_VALUE_BEGIN__/ { capture=1; next }
    /__DBRE_VALUE_END__/ { capture=0 }
    capture && $0 !~ /^$/ {
      gsub(/^ +| +$/, "", $0)
      if ($0 ~ /^Elapsed:/) next
      if ($0 ~ /^no rows selected/i) next
      if ($0 ~ /^rows selected/i) next
      print
      exit
    }
  ' "$TMP_OUT"
  rm -f "$TMP_SQL" "$TMP_OUT"
}

detect_datapump_path() {
  SQLPLUS="$1"
  SID="$2"
  HOME_DIR="$3"
  VALUE="$(run_sql_value "$SQLPLUS" "$SID" "$HOME_DIR" \
    "select directory_path from dba_directories where directory_name = 'DATAPUMP';")"
  if [ -z "$VALUE" ]; then
    VALUE="$(run_sql_value "$SQLPLUS" "$SID" "$HOME_DIR" \
      "select directory_path from dba_directories where directory_name = 'DATA_PUMP_DIR';")"
  fi
  if [ -n "$VALUE" ]; then
    echo "$VALUE"
    return
  fi
  for p in /backup/datapump /backup/dump /u02/datapump /u01/app/oracle/admin/"$SID"/dpdump; do
    [ -d "$p" ] && echo "$p" && return
  done
  echo "/backup/datapump"
}

detect_archive_path() {
  SQLPLUS="$1"
  SID="$2"
  HOME_DIR="$3"
  VALUE="$(run_sql_value "$SQLPLUS" "$SID" "$HOME_DIR" \
    "select destination from v\$archive_dest where status='VALID' and target='PRIMARY' and destination is not null and rownum=1;")"
  VALUE="$(printf '%s' "$VALUE" | sed 's/^LOCATION=//')"
  [ -n "$VALUE" ] && echo "$VALUE" || echo "AUTO"
}

detect_fra_path() {
  SQLPLUS="$1"
  SID="$2"
  HOME_DIR="$3"
  run_sql_value "$SQLPLUS" "$SID" "$HOME_DIR" "select value from v\$parameter where name='db_recovery_file_dest';"
}

detect_rman_path() {
  for p in /backup/rman /backup/RMAN /backup /u02/backup/rman /orabackup /rman; do
    [ -d "$p" ] && echo "$p" && return
  done
  echo "/backup/rman"
}

detect_sendemail() {
  for p in /home/oracle/sendEmail-v1.56/sendEmail.pl /home/oracle/sendEmail.pl /usr/local/bin/sendEmail.pl; do
    [ -x "$p" ] && echo "$p" && return
  done
  echo "/home/oracle/sendEmail-v1.56/sendEmail.pl"
}

HOSTNAME_ALVO="$(hostname_short)"
ORACLE_SID_DETECTED="${ORACLE_SID:-$(detect_sid_from_pmon)}"

if [ -z "$ORACLE_SID_DETECTED" ]; then
  echo "No Oracle SID detected from PMON. Set ORACLE_SID and run again." >&2
  exit 1
fi

ORACLE_HOME_DETECTED="${ORACLE_HOME:-$(detect_oracle_home_from_oratab "$ORACLE_SID_DETECTED")}"
if [ -z "$ORACLE_HOME_DETECTED" ]; then
  ORACLE_HOME_DETECTED="$(detect_oracle_home_from_process "$ORACLE_SID_DETECTED")"
fi
ORACLE_HOME_DETECTED="$(printf '%s' "$ORACLE_HOME_DETECTED" | sed 's:/*$::')"

if [ -z "$ORACLE_HOME_DETECTED" ]; then
  echo "No Oracle Home detected. Set ORACLE_HOME and run again." >&2
  exit 1
fi

SQLPLUS="$ORACLE_HOME_DETECTED/bin/sqlplus"
LSNRCTL="$ORACLE_HOME_DETECTED/bin/lsnrctl"
RMAN_PATH="$(detect_rman_path)"
DATAPUMP_PATH="$([ -x "$SQLPLUS" ] && detect_datapump_path "$SQLPLUS" "$ORACLE_SID_DETECTED" "$ORACLE_HOME_DETECTED" || echo "/backup/datapump")"
ARCHIVE_PATH="$([ -x "$SQLPLUS" ] && detect_archive_path "$SQLPLUS" "$ORACLE_SID_DETECTED" "$ORACLE_HOME_DETECTED" || echo "AUTO")"
FRA_PATH="$([ -x "$SQLPLUS" ] && detect_fra_path "$SQLPLUS" "$ORACLE_SID_DETECTED" "$ORACLE_HOME_DETECTED" || echo "")"
FRA_ENABLED="false"
[ -n "$FRA_PATH" ] && FRA_ENABLED="true"
SENDEMAIL_PL="$(detect_sendemail)"

CONFIG_FILE="$CONFIG_DIR/${HOSTNAME_ALVO}_${ORACLE_SID_DETECTED}.env"

cat > "$CONFIG_FILE" <<EOF
# Oracle DBRE Agent - auto-discovered environment configuration
# Generated on $(date '+%Y-%m-%d %H:%M:%S')

CLIENTE="$CLIENTE"
AMBIENTE="$AMBIENTE"
HOSTNAME_ALVO="$HOSTNAME_ALVO"

ORACLE_SID="$ORACLE_SID_DETECTED"
ORACLE_HOME="$ORACLE_HOME_DETECTED"
SQLPLUS="$SQLPLUS"
LSNRCTL="$LSNRCTL"
NLS_LANG="AMERICAN_AMERICA.AL32UTF8"

RMAN_PATH="$RMAN_PATH"
DATAPUMP_PATH="$DATAPUMP_PATH"
ORACLE_DATAPUMP_DIR="$DATAPUMP_PATH"

FRA_ENABLED="$FRA_ENABLED"
FRA_PATH="$FRA_PATH"
ARCHIVE_PATH="$ARCHIVE_PATH"

EMAIL_ALERTA="$EMAIL_ALERTA"
EMAIL_FROM="$EMAIL_ALERTA"
MAIL_MODE="sendEmail"
SENDMAIL="/usr/sbin/sendmail"
SENDEMAIL_PL="$SENDEMAIL_PL"
SMTP_SERVER="smtp.hostinger.com:587"
SMTP_USER="$EMAIL_ALERTA"
SMTP_PASS="CHANGE_ME"
SMTP_TLS="yes"
SEND_ACTION_PLAN_EMAIL="true"
CLIENT_LOGO_URL="https://www.slax.com.br/logos/Mundial-Logo-Slogam-1.png"
SIGNATURE_LOGO_URL="https://www.slax.com.br/logos/Allied-IT-colorido.png"

AI_MODE="RECOMMEND_APPROVAL"
AUTO_EXECUTE="false"

TABLESPACE_WARNING_PCT="85"
TABLESPACE_CRITICAL_PCT="95"
FILESYSTEM_WARNING_FREE_PCT="20"
FILESYSTEM_CRITICAL_FREE_PCT="10"
BACKUP_MAX_AGE_HOURS="30"
DATAPUMP_MAX_AGE_HOURS="30"
LOCK_WARNING_MINUTES="30"
EOF

chmod 600 "$CONFIG_FILE"

echo "Config generated: $CONFIG_FILE"
echo
echo "Review and adjust at least:"
echo "  CLIENTE"
echo "  AMBIENTE"
echo "  EMAIL_ALERTA / EMAIL_FROM"
echo "  SMTP_USER / SMTP_PASS"
echo "  RMAN_PATH if backups are stored elsewhere"
echo
echo "Run:"
echo "  ./collectors/linux/collect_oracle_health.sh $CONFIG_FILE"
echo "  ./ai/analyze_findings.sh $ROOT_DIR $CONFIG_FILE"
