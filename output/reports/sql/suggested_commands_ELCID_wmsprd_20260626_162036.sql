-- Oracle DBRE Agent - comandos sugeridos para aprovacao DBA
-- Client: MUNDIAL LOGISTICS
-- Environment: PRODUCAO
-- Host: ELCID
-- SID: wmsprd
-- Run ID: 20260626_162036
-- Gerado em: 2026-07-12 09:02:20
--
-- ATENCAO:
-- 1. Este arquivo nao foi executado automaticamente.
-- 2. Revisar seletividade, impacto, backup, janela e rollback antes de aprovar.
-- 3. Execute somente os blocos aprovados pelo DBA responsavel.

set echo on
set timing on

-- ============================================================
-- CREATE INDEX sugerido - rank 1 - MUNDIAL.INV_UA_UAS
-- SQL_ID(s): 8yhzku5uv3fu9
-- Colunas: UA_REF_EXT
-- Evidencia: Exec=31949 Buffers=4113066812 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_1 ON MUNDIAL.INV_UA_UAS (UA_REF_EXT) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 2 - MUNDIAL.ORD_CO_CUSTOMER_ORDERS
-- SQL_ID(s): cp7cmq49j9qrg
-- Colunas: CO_STATUS_VALUE
-- Evidencia: Exec=16614 Buffers=1309605188 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_ORD_CO_CUSTOMER__2 ON MUNDIAL.ORD_CO_CUSTOMER_ORDERS (CO_STATUS_VALUE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 3 - MUNDIAL.ORD_WAV_WAVES
-- SQL_ID(s): 9x140va59b49y
-- Colunas: WAV_STATUS_VALUE
-- Evidencia: Exec=413 Buffers=1141706908 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_3 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 4 - MUNDIAL.ORD_CO_CUSTOMER_ORDERS
-- SQL_ID(s): 9y8uzx01wbn93
-- Colunas: CO_STATUS_VALUE
-- Evidencia: Exec=12813 Buffers=1015867611 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_ORD_CO_CUSTOMER__4 ON MUNDIAL.ORD_CO_CUSTOMER_ORDERS (CO_STATUS_VALUE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 5 - MUNDIAL.ORD_WAV_WAVES
-- SQL_ID(s): cff05famb0aqd
-- Colunas: WAV_STATUS_VALUE
-- Evidencia: Exec=16161 Buffers=1009742831 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_5 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 6 - MUNDIAL.MND_WAL_WAV_LOAD
-- SQL_ID(s): cff05famb0aqd
-- Colunas: WAL_DT_LAST_UPDATE
-- Evidencia: Exec=16161 Buffers=1009742831 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_MND_WAL_WAV_LOAD_6 ON MUNDIAL.MND_WAL_WAV_LOAD (WAL_DT_LAST_UPDATE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 7 - MUNDIAL.HOST_TKD_H_TASK_DETAIL
-- SQL_ID(s): 1cz92p8pwwyfa
-- Colunas: TKD_LAST_UPDATE
-- Evidencia: Exec=67162 Buffers=955534466 Disk=101
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_HOST_TKD_H_TASK__7 ON MUNDIAL.HOST_TKD_H_TASK_DETAIL (TKD_LAST_UPDATE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 8 - MUNDIAL.ORD_WAV_WAVES
-- SQL_ID(s): 0u8f9rutjta39
-- Colunas: WAV_STATUS_VALUE
-- Evidencia: Exec=7040 Buffers=687436106 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_8 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 9 - MUNDIAL.INV_UA_UAS
-- SQL_ID(s): fbfv84um8h8x2
-- Colunas: UA_BARCODE, UA_REF_EXT
-- Evidencia: Exec=3764 Buffers=612660119 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_9 ON MUNDIAL.INV_UA_UAS (UA_BARCODE, UA_REF_EXT) ONLINE;

-- ============================================================
-- CREATE INDEX sugerido - rank 10 - MUNDIAL.INV_UA_UAS
-- SQL_ID(s): ck75uhy8u3jyj
-- Colunas: UA_BARCODE, UA_REF_EXT
-- Evidencia: Exec=3751 Buffers=610544325 Disk=0
-- Validar seletividade, estatisticas, indices existentes e impacto em DML.
-- FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_10 ON MUNDIAL.INV_UA_UAS (UA_BARCODE, UA_REF_EXT) ONLINE;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE DEFAULT LIMIT FAILED_LOGIN_ATTEMPTS 10;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE DEFAULT LIMIT PASSWORD_LIFE_TIME 180;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE DEFAULT LIMIT PASSWORD_LOCK_TIME 1;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE DEFAULT LIMIT PASSWORD_REUSE_MAX 10;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE DEFAULT LIMIT PASSWORD_REUSE_TIME 365;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE GSM_PROF LIMIT FAILED_LOGIN_ATTEMPTS 10;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE HORUS_PROFILE LIMIT FAILED_LOGIN_ATTEMPTS 10;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE HORUS_PROFILE LIMIT PASSWORD_LIFE_TIME 180;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE HORUS_PROFILE LIMIT PASSWORD_REUSE_MAX 10;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE HORUS_PROFILE LIMIT PASSWORD_REUSE_TIME 365;

-- ============================================================
-- ALTER PROFILE sugerido - validar usuarios afetados antes de aplicar
ALTER PROFILE ORA_STIG_PROFILE LIMIT PASSWORD_LOCK_TIME 1;

-- ============================================================
-- Validacoes recomendadas antes/depois
select owner, object_type, object_name, status from dba_objects where status <> 'VALID' and owner not in ('SYS','SYSTEM') order by owner, object_type, object_name;
select profile, resource_name, limit from dba_profiles where resource_type = 'PASSWORD' order by profile, resource_name;
exit
