#!/bin/bash

set -u

ROOT_DIR="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
CONFIG_FILE="${2:-$ROOT_DIR/config/MLGLNXPORA01.env}"
CLIENT_EMAIL="${3:-leandrolps@gmail.com}"
LATEST_DIR="$ROOT_DIR/output/latest"
METRICS_JSON="$LATEST_DIR/metrics.json"
TOPSQL_OUT="$LATEST_DIR/top_sql.out"
QUERY_RECOMMENDATIONS_OUT="$LATEST_DIR/query_recommendations.out"
INDEX_RECOMMENDATIONS_OUT="$LATEST_DIR/index_recommendations.out"
HEALTH_SCORE_JSON="$LATEST_DIR/health_score.json"
CLIENT_REPORT_HTML="$LATEST_DIR/client_sql_report.html"
CLIENT_EMAIL_HTML="$LATEST_DIR/client_sql_email.html"
ASSET_DIR="$ROOT_DIR/assets"
CLIENT_LOGO="$ASSET_DIR/Mundial-Logo-Slogam-1.png"
SIGNATURE_LOGO="$ASSET_DIR/Allied-IT-colorido.png"

if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
fi

EMAIL_FROM="${EMAIL_FROM:-${EMAIL_ALERTA:-dba@slax.com.br}}"
MAIL_MODE="${MAIL_MODE:-sendmail}"
SENDMAIL="${SENDMAIL:-/usr/sbin/sendmail}"
SENDEMAIL_PL="${SENDEMAIL_PL:-/home/oracle/sendEmail-v1.56/sendEmail.pl}"
SMTP_SERVER="${SMTP_SERVER:-smtp.hostinger.com:587}"
SMTP_USER="${SMTP_USER:-$EMAIL_FROM}"
SMTP_PASS="${SMTP_PASS:-}"
SMTP_TLS="${SMTP_TLS:-yes}"
CLIENT_LOGO_URL="${CLIENT_LOGO_URL:-}"
SIGNATURE_LOGO_URL="${SIGNATURE_LOGO_URL:-}"

if [ ! -f "$METRICS_JSON" ] || [ ! -f "$TOPSQL_OUT" ]; then
  echo "Coleta nao encontrada em $LATEST_DIR. Rode primeiro o collect_oracle_health.sh." >&2
  exit 1
fi

get_metric() {
  KEY="$1"
  sed -n "s/.*\"$KEY\": \"\\([^\"]*\\)\".*/\\1/p" "$METRICS_JSON" 2>/dev/null | head -1
}

html_escape() {
  sed \
    -e 's/\&/\&amp;/g' \
    -e 's/</\&lt;/g' \
    -e 's/>/\&gt;/g' \
    -e 's/"/\&quot;/g'
}

RUN_ID="$(get_metric run_id)"
CLIENT="$(get_metric client)"
ENVIRONMENT="$(get_metric environment)"
HOST="$(get_metric hostname_actual)"
SID="$(get_metric oracle_sid)"

[ -n "$RUN_ID" ] || RUN_ID="unknown"
[ -n "$CLIENT" ] || CLIENT="unknown"
[ -n "$ENVIRONMENT" ] || ENVIRONMENT="unknown"
[ -n "$HOST" ] || HOST="unknown"
[ -n "$SID" ] || SID="unknown"

TOP_SQL_COUNT="$(awk -F'|' '$1 ~ /^TOPSQL_/ { if (!seen[$3]++) c++ } END{print c+0}' "$TOPSQL_OUT")"
REC_COUNT="$(awk -F'|' '$1=="QUERY_REC"{ if (!seen[$2 "|" $4]++) c++ } END{print c+0}' "$QUERY_RECOMMENDATIONS_OUT" 2>/dev/null)"
INDEX_REC_COUNT="$(awk -F'|' '$1=="INDEX_RECOMMENDATION"{c++} END{print c+0}' "$INDEX_RECOMMENDATIONS_OUT" 2>/dev/null)"
TOP_ELAPSED="$(awk -F'|' '$1=="TOPSQL_ELAPSED"{print $5; exit}' "$TOPSQL_OUT")"
TOP_BUFFERS="$(awk -F'|' '$1=="TOPSQL_BUFFER"{print $7; exit}' "$TOPSQL_OUT")"

get_health_number() {
  KEY="$1"
  sed -n "s/.*\"$KEY\": \\([0-9-][0-9-]*\\).*/\\1/p" "$HEALTH_SCORE_JSON" 2>/dev/null | head -1
}

get_health_text() {
  KEY="$1"
  sed -n "s/.*\"$KEY\": \"\\([^\"]*\\)\".*/\\1/p" "$HEALTH_SCORE_JSON" 2>/dev/null | head -1
}

OVERALL_SCORE="$(get_health_number overall_score)"
SCORE_CLASS="$(get_health_text score_class)"
TREND_TEXT="$(get_health_text trend)"
AVAILABILITY_SCORE="$(get_health_number availability)"
CAPACITY_SCORE="$(get_health_number capacity)"
BACKUP_SCORE="$(get_health_number backup_recovery)"
PERFORMANCE_SCORE="$(get_health_number performance)"
SECURITY_SCORE="$(get_health_number security)"
OPERATIONS_SCORE="$(get_health_number operations)"

[ -n "$OVERALL_SCORE" ] || OVERALL_SCORE="N/A"
[ -n "$TREND_TEXT" ] || TREND_TEXT="N/A"
[ -n "$AVAILABILITY_SCORE" ] || AVAILABILITY_SCORE="0"
[ -n "$CAPACITY_SCORE" ] || CAPACITY_SCORE="0"
[ -n "$BACKUP_SCORE" ] || BACKUP_SCORE="0"
[ -n "$PERFORMANCE_SCORE" ] || PERFORMANCE_SCORE="0"
[ -n "$SECURITY_SCORE" ] || SECURITY_SCORE="0"
[ -n "$OPERATIONS_SCORE" ] || OPERATIONS_SCORE="0"

SCORE_LABEL="SAUDAVEL"
SCORE_COLOR="#16803c"
SCORE_BG="#e8f7ee"
if [ "$SCORE_CLASS" = "critical" ]; then
  SCORE_LABEL="CRITICO"
  SCORE_COLOR="#b42318"
  SCORE_BG="#fde8e7"
elif [ "$SCORE_CLASS" = "warning" ]; then
  SCORE_LABEL="ATENCAO"
  SCORE_COLOR="#b7791f"
  SCORE_BG="#fff4db"
elif [ "$OVERALL_SCORE" = "N/A" ]; then
  SCORE_LABEL="N/A"
  SCORE_COLOR="#52606d"
  SCORE_BG="#eef2f6"
fi

cat > "$CLIENT_REPORT_HTML" <<EOF
<!doctype html>
<html lang="pt-br">
<head>
<meta charset="utf-8">
<style>
body { margin:0; padding:0; background:#eef3f7; color:#17202a; font-family:Arial,Helvetica,sans-serif; font-size:14px; }
.wrap { max-width:1180px; margin:0 auto; padding:26px; }
.hero { background:#102f4f; color:#fff; padding:26px 28px; border-radius:8px 8px 0 0; }
.hero h1 { margin:0 0 8px 0; font-size:26px; letter-spacing:0; }
.hero .meta { color:#d9e8f5; font-size:13px; line-height:1.5; }
.panel { background:#fff; border:1px solid #d6e0ea; padding:18px; margin-bottom:14px; }
.grid { display:table; width:100%; border-spacing:10px; margin:8px -10px; }
.card { display:table-cell; background:#fff; border:1px solid #d6e0ea; padding:16px; border-radius:6px; width:25%; }
.label { color:#52606d; text-transform:uppercase; font-size:11px; font-weight:bold; }
.value { font-size:26px; font-weight:bold; margin-top:6px; color:#102f4f; }
table { width:100%; border-collapse:collapse; margin-top:10px; table-layout:fixed; }
th, td { border:1px solid #d6e0ea; padding:8px; text-align:left; vertical-align:top; overflow-wrap:anywhere; word-break:break-word; }
th { background:#eaf1f7; color:#102f4f; }
.badge { display:inline-block; border-radius:4px; padding:4px 7px; color:#fff; font-size:11px; font-weight:bold; }
.critical { background:#b42318; }
.warning { background:#b7791f; }
.info { background:#1f4e79; }
.note { color:#52606d; font-size:12px; line-height:1.45; }
pre { background:#f8fafc; color:#111827; border:1px solid #cbd5e1; padding:12px; border-radius:6px; overflow:auto; white-space:pre-wrap; font-family:Consolas,'Courier New',monospace; font-size:13px; line-height:1.45; }
.sql-sample-label { color:#52606d; font-size:12px; font-weight:bold; margin-bottom:6px; }
.sql-sample { display:block; max-width:100%; box-sizing:border-box; white-space:pre-wrap; overflow-wrap:anywhere; word-break:break-word; font-family:Consolas,'Courier New',monospace; font-size:12px; line-height:1.35; background:#f8fafc; color:#111827; border:1px solid #cbd5e1; border-radius:6px; padding:9px; }
.sql-row td { background:#fbfdff; }
.score-pill { display:inline-block; background:$SCORE_BG; color:$SCORE_COLOR; border:1px solid $SCORE_COLOR; border-radius:999px; padding:6px 12px; font-weight:bold; font-size:12px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="hero">
    <h1>Relatorio de SQLs Custosas</h1>
    <div class="meta">Cliente: $CLIENT | Ambiente: $ENVIRONMENT | Host: $HOST | SID: $SID | Run ID: $RUN_ID</div>
  </div>
  <div class="panel" style="background:#ffffff;border:1px solid #d6e0ea;border-left:8px solid $SCORE_COLOR;padding:22px;margin-bottom:14px;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-collapse:collapse;border:0;margin:0;">
      <tr>
        <td style="border:0;padding:0 22px 0 0;vertical-align:middle;width:165px;">
          <div style="width:132px;height:132px;border-radius:50%;background:$SCORE_BG;border:6px solid $SCORE_COLOR;text-align:center;">
            <div style="font-size:44px;line-height:48px;font-weight:bold;color:$SCORE_COLOR;padding-top:27px;">$OVERALL_SCORE</div>
            <div style="font-size:12px;color:$SCORE_COLOR;font-weight:bold;">/ 100</div>
          </div>
        </td>
        <td style="border:0;padding:0;vertical-align:middle;">
          <h2 style="margin:0 0 8px 0;color:#102f4f;font-size:24px;">DBRE Health Score</h2>
          <div style="margin-bottom:10px;">
            <span class="score-pill">$SCORE_LABEL</span>
            <span style="display:inline-block;margin-left:8px;color:#52606d;font-size:13px;">Trend: <strong>$TREND_TEXT</strong></span>
          </div>
          <div style="color:#334e68;font-size:14px;line-height:1.45;">
            Score operacional consolidado do ambiente Oracle, ponderando disponibilidade, capacidade, backup, performance, seguranca e operacao.
          </div>
        </td>
      </tr>
    </table>
  </div>
  <div class="panel">
    <h2>Score Por Dominio</h2>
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
      <div class="card"><div class="label">SQLs Unicas Avaliadas</div><div class="value">$TOP_SQL_COUNT</div></div>
      <div class="card"><div class="label">Melhorias Detectadas</div><div class="value">$REC_COUNT</div></div>
      <div class="card"><div class="label">Drafts de Indice</div><div class="value">$INDEX_REC_COUNT</div></div>
      <div class="card"><div class="label">Maior Elapsed(s)</div><div class="value">$TOP_ELAPSED</div></div>
    </div>
    <p class="note">Este relatorio e focado somente em performance SQL. As consultas de diagnostico ja foram executadas pelo agente; abaixo ficam evidencias e melhorias sugeridas para aprovacao tecnica.</p>
  </div>
  <div class="panel">
    <h2>Resumo Executivo</h2>
    <table>
      <tr><th>Ponto</th><th>Leitura</th><th>Acao Recomendada</th></tr>
      <tr><td>Maior consumo por tempo</td><td>Top elapsed total: $TOP_ELAPSED segundos</td><td>Priorizar SQLs com alto elapsed total e alto volume de execucao.</td></tr>
      <tr><td>Maior consumo por buffer</td><td>Top buffer gets: $TOP_BUFFERS</td><td>Revisar planos com leitura logica alta, full scans e oportunidades de indice seletivo.</td></tr>
      <tr><td>Indices sugeridos</td><td>$INDEX_REC_COUNT comando(s) gerado(s) quando havia coluna inferida por predicado.</td><td>Validar seletividade, indices existentes e impacto em DML antes de executar.</td></tr>
    </table>
  </div>
  <div class="panel">
    <h2>Top SQL por Custo</h2>
    <table>
      <tr><th>Tipo</th><th>Rank</th><th>SQL ID</th><th>Exec</th><th>Elapsed(s)</th><th>CPU(s)</th><th>Buffers</th><th>Schema</th></tr>
EOF

awk -F'|' '$1 ~ /^TOPSQL_/ {print}' "$TOPSQL_OUT" | head -20 | while IFS='|' read -r TYPE RANK SQL_ID EXEC ELAPSED CPU BUFFERS DISK SCHEMA SQL_TEXT; do
  cat >> "$CLIENT_REPORT_HTML" <<EOF
      <tr><td>$TYPE</td><td>$RANK</td><td>$SQL_ID</td><td>$EXEC</td><td>$ELAPSED</td><td>$CPU</td><td>$BUFFERS</td><td>$(printf '%s' "$SCHEMA" | html_escape)</td></tr>
      <tr class="sql-row"><td colspan="8"><div class="sql-sample-label">Amostra SQL</div><div class="sql-sample">$(printf '%s' "$SQL_TEXT" | html_escape)</div></td></tr>
EOF
done

cat >> "$CLIENT_REPORT_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Melhorias Recomendadas</h2>
    <table>
      <tr><th>Severidade</th><th>Categoria</th><th>SQL ID</th><th>Schema</th><th>Evidencia</th><th>Melhoria</th></tr>
EOF

if [ -f "$QUERY_RECOMMENDATIONS_OUT" ]; then
  awk -F'|' '$1=="QUERY_REC"{ if (!seen[$2 "|" $4]++) print $2 "|" $3 "|" $4 "|" $5 "|" $6 "|" $7 "|" $8 }' "$QUERY_RECOMMENDATIONS_OUT" | head -30 | while IFS='|' read -r SQL_ID SCHEMA CATEGORY SEVERITY EVIDENCE RECOMMENDATION SQL_TEXT; do
    cat >> "$CLIENT_REPORT_HTML" <<EOF
      <tr><td><span class="badge $SEVERITY">$(printf '%s' "$SEVERITY" | tr '[:lower:]' '[:upper:]')</span></td><td>$(printf '%s' "$CATEGORY" | html_escape)</td><td>$SQL_ID</td><td>$(printf '%s' "$SCHEMA" | html_escape)</td><td>$(printf '%s' "$EVIDENCE" | html_escape)</td><td>$(printf '%s' "$RECOMMENDATION" | html_escape)</td></tr>
      <tr class="sql-row"><td colspan="6"><div class="sql-sample-label">Amostra SQL</div><div class="sql-sample">$(printf '%s' "$SQL_TEXT" | html_escape)</div></td></tr>
EOF
  done
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
    </table>
  </div>
  <div class="panel">
    <h2>Necessidade de Revisao de Indices</h2>
    <p class="note">O agente identificou SQLs com indicios de oportunidade de indice, mas este relatorio do cliente nao apresenta comandos de CREATE INDEX. A criacao deve ser validada tecnicamente pelo DBA antes de qualquer mudanca.</p>
EOF

if [ -f "$INDEX_RECOMMENDATIONS_OUT" ] && grep -q '^INDEX_RECOMMENDATION|' "$INDEX_RECOMMENDATIONS_OUT"; then
  awk -F'|' '$1=="INDEX_RECOMMENDATION"{print}' "$INDEX_RECOMMENDATIONS_OUT" | while IFS='|' read -r TYPE RANK OWNER OBJECT SQL_ID EXEC BUFFERS DISK COLS _CREATE_SQL EVIDENCE; do
    cat >> "$CLIENT_REPORT_HTML" <<EOF
    <h3>$(printf '%s.%s' "$OWNER" "$OBJECT" | html_escape) | SQL_ID $SQL_ID</h3>
    <table>
      <tr><th>Colunas Candidatas</th><th>Exec</th><th>Buffers</th><th>Disk Reads</th><th>Evidencia</th><th>Orientacao</th></tr>
      <tr><td>$(printf '%s' "$COLS" | html_escape)</td><td>$EXEC</td><td>$BUFFERS</td><td>$DISK</td><td>$(printf '%s' "$EVIDENCE" | html_escape)</td><td>Validar seletividade, indices existentes, impacto em DML e janela de mudanca antes de aprovar criacao de indice.</td></tr>
    </table>
EOF
  done
else
  cat >> "$CLIENT_REPORT_HTML" <<EOF
    <p class="note">Nenhuma necessidade objetiva de revisao de indice foi destacada nesta coleta.</p>
EOF
fi

cat >> "$CLIENT_REPORT_HTML" <<EOF
  </div>
</div>
</body>
</html>
EOF

cat > "$CLIENT_EMAIL_HTML" <<EOF
<!doctype html>
<html lang="pt-br">
<head>
<meta charset="utf-8">
<style>
body { margin:0; padding:0; background:#eef3f7; color:#17202a; font-family:Arial,Helvetica,sans-serif; font-size:14px; }
.email { max-width:760px; margin:24px auto; background:#ffffff; border:1px solid #d6e0ea; border-radius:8px; overflow:hidden; }
.top { padding:18px 26px; border-bottom:1px solid #e3ebf2; background:#ffffff; }
.top img { max-width:240px; width:240px; height:auto; display:block; }
.header { background:#102f4f; color:#ffffff; padding:22px 26px; }
.header h1 { margin:0 0 6px 0; font-size:22px; letter-spacing:0; }
.header p { margin:0; color:#d9e8f5; font-size:13px; }
.content { padding:24px 26px; font-size:14px; line-height:1.55; }
.content p { margin:0 0 14px 0; }
.box { background:#f8fafc; border:1px solid #d6e0ea; border-left:5px solid #1f4e79; padding:14px 16px; margin:18px 0; border-radius:6px; }
.box strong { color:#102f4f; }
.attach { display:inline-block; background:#eaf1f7; border:1px solid #c7d6e3; padding:8px 11px; border-radius:6px; color:#102f4f; font-weight:bold; font-size:13px; }
.signature { padding:20px 26px 24px 26px; border-top:1px solid #e3ebf2; background:#ffffff; }
.signature .name { font-weight:bold; color:#102f4f; margin-bottom:8px; }
.signature img { max-width:150px; width:150px; height:auto; display:block; margin-top:10px; }
.footer { padding:14px 26px; background:#f8fafc; color:#52606d; font-size:12px; border-top:1px solid #e3ebf2; }
</style>
</head>
<body>
  <div class="email">
    <div class="top">
EOF

if [ -n "$CLIENT_LOGO_URL" ]; then
  cat >> "$CLIENT_EMAIL_HTML" <<EOF
      <img src="$CLIENT_LOGO_URL" alt="Mundial Logistics" width="240" style="max-width:240px;width:240px;height:auto;display:block;">
EOF
else
  cat >> "$CLIENT_EMAIL_HTML" <<EOF
      <strong>Mundial Logistics</strong>
EOF
fi

cat >> "$CLIENT_EMAIL_HTML" <<EOF
    </div>
    <div class="header">
      <h1>Relatório de SQLs Custosas</h1>
      <p>$CLIENT | Ambiente $ENVIRONMENT | Análise DBRE Oracle</p>
    </div>
    <div class="content">
      <p>Prezados,</p>
      <p>Encaminhamos em anexo o relatório de análise de SQLs custosas do ambiente Oracle da Mundial Logistics.</p>
      <p>O objetivo deste relatório é apresentar, de forma objetiva, as principais consultas e rotinas com maior consumo de recursos, destacando evidências de execução, consumo de CPU, tempo decorrido, leituras lógicas e possíveis oportunidades de melhoria.</p>
      <div class="box">
        <strong>Conteúdo do relatório:</strong><br>
        - Health Score do ambiente e score por domínio<br>
        - Top SQLs por custo<br>
        - Recomendações de melhoria por SQL_ID<br>
        - Sugestões de criação de índice quando houver evidência suficiente<br>
        - Pontos que exigem validação técnica antes de qualquer alteração
      </div>
      <p>As recomendações apresentadas não executam alterações automaticamente. Qualquer ação corretiva deve passar por validação técnica, aprovação da equipe responsável e janela de mudança adequada.</p>
      <p><span class="attach">Anexo: client_sql_report.html</span></p>
      <p>Ficamos à disposição para apoiar na priorização das ações e na análise detalhada dos SQL_IDs destacados.</p>
    </div>
    <div class="signature">
      <div class="name">Atenciosamente,</div>
      <div>Equipe Allied IT</div>
EOF

if [ -n "$SIGNATURE_LOGO_URL" ]; then
  cat >> "$CLIENT_EMAIL_HTML" <<EOF
      <img src="$SIGNATURE_LOGO_URL" alt="Allied IT" width="150" style="max-width:150px;width:150px;height:auto;display:block;margin-top:10px;">
EOF
fi

cat >> "$CLIENT_EMAIL_HTML" <<EOF
    </div>
    <div class="footer">
      Este email foi gerado a partir do processo DBRE Oracle. O relatório completo segue apenas em anexo para melhor visualização.
    </div>
  </div>
</body>
</html>
EOF

SUBJECT="Relatorio SQLs Custosas - $CLIENT - $ENVIRONMENT - $HOST/$SID"

if [ "$MAIL_MODE" = "sendmail" ] && [ -x "$SENDMAIL" ]; then
  BOUNDARY="DBRE_CLIENT_SQL_${RUN_ID}_$$"
  {
    echo "To: $CLIENT_EMAIL"
    echo "From: $EMAIL_FROM"
    echo "Subject: $SUBJECT"
    echo "MIME-Version: 1.0"
    echo "Content-Type: multipart/mixed; boundary=\"$BOUNDARY\""
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: text/html; charset=UTF-8"
    echo "Content-Transfer-Encoding: 8bit"
    echo
    cat "$CLIENT_EMAIL_HTML"
    echo
    echo "--$BOUNDARY"
    echo "Content-Type: text/html; name=\"client_sql_report.html\""
    echo "Content-Disposition: attachment; filename=\"client_sql_report.html\""
    echo "Content-Transfer-Encoding: base64"
    echo
    base64 "$CLIENT_REPORT_HTML"
    echo
    echo "--$BOUNDARY--"
  } | "$SENDMAIL" -t
  echo "Sent client SQL report to $CLIENT_EMAIL with HTML attachment"
elif [ "$MAIL_MODE" = "sendEmail" ] && [ -x "$SENDEMAIL_PL" ]; then
  if [ -z "$SMTP_PASS" ] || [ "$SMTP_PASS" = "CHANGE_ME" ]; then
    echo "Client SQL report not sent. Set SMTP_PASS in $CONFIG_FILE"
    exit 1
  fi
  "$SENDEMAIL_PL" \
    -f "$EMAIL_FROM" \
    -t "$CLIENT_EMAIL" \
    -u "$SUBJECT" \
    -o "message-file=$CLIENT_EMAIL_HTML" \
    -o "message-content-type=html" \
    -a "$CLIENT_REPORT_HTML" \
    -s "$SMTP_SERVER" \
    -xu "$SMTP_USER" \
    -xp "$SMTP_PASS" \
    -o "tls=$SMTP_TLS"
  RC=$?
  if [ "$RC" -eq 0 ]; then
    echo "Sent client SQL report to $CLIENT_EMAIL via sendEmail.pl with HTML attachment"
  else
    echo "sendEmail.pl failed with rc=$RC"
    exit "$RC"
  fi
else
  echo "Client SQL report not sent. Check MAIL_MODE=$MAIL_MODE, SENDMAIL=$SENDMAIL, SENDEMAIL_PL=$SENDEMAIL_PL"
  exit 1
fi
