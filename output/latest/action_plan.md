# Oracle DBRE Action Plan

Run ID: 20260626_162036
Client: MUNDIAL LOGISTICS
Environment: PRODUCAO
Host: ELCID
SID: wmsprd

Mode: recommendation only. No corrective action is executed automatically.

## DBRE Health Score

Overall score: 97/100
Trend: stable

Domain scores:

- Availability: 100
- Capacity: 100
- Backup/Recovery: 100
- Performance: 90
- Security: 96
- Operations: 100

## Base de Conhecimento DBRE

RAG local habilitado. Nenhuma API externa foi chamada.


Modo: RAG local sem IA externa.

## Revisao de indices e SQL caro

- Severidade de referencia: info
- Evidencia: 10 CREATE INDEX sugerido(s), 63 melhoria(s) de query e 15 candidato(s) de indice encontrados.
- Causa provavel: - Predicado sem indice adequado. - Estatisticas desatualizadas. - Baixa seletividade da coluna. - Plano aceitavel para tabela pequena ou consulta analitica.
- Orientacao: Criar indice somente apos validar seletividade, impacto em DML, estatisticas e indices existentes parecidos. Em producao, preferir janela aprovada e teste com plano antes/depois.
- Validacao: ```sql select * from table(dbms_xplan.display_cursor('<SQL_ID>', null, 'ALLSTATS LAST +PEEKED_BINDS')); select column_name, num_distinct, density, num_nulls, histogram from dba_tab_col_statistics where owner = '<OWNER>' and table_name = '<TABLE_NAME>'; select i.owner, i.index_name, i.uniqueness, i.status, i.visibility, listagg(ic.column_name, ', ') within group (order by ic.column_position) columns from dba_indexe...
- Fonte: knowledge/oracle/index_review.md

## Profiles e seguranca

- Severidade de referencia: warning
- Evidencia: 11 risco(s) de profile encontrados.
- Causa provavel: - Profiles antigos sem politica de senha. - Usuarios de aplicacao usando `DEFAULT`. - Excecoes criadas sem revisao periodica.
- Orientacao: Alterar profile somente apos confirmar usuarios afetados e compatibilidade da aplicacao. Evitar bloqueio indevido de usuarios tecnicos.
- Validacao: ```sql select profile, resource_name, limit from dba_profiles where resource_type = 'PASSWORD' order by profile, resource_name; select username, profile, account_status from dba_users where profile = '<PROFILE_NAME>' order by username; ```
- Fonte: knowledge/oracle/profile_security.md

## Politica de mudanca em producao

- Severidade de referencia: info
- Evidencia: Politica de producao aplicada para orientar aprovacao e validacao previa.
- Causa provavel: Validar com evidencias coletadas.
- Orientacao: - O agente nunca executa acao corretiva automaticamente.
- Validacao: - Confirmar backup valido. - Confirmar filesystem e capacidade. - Confirmar impacto em aplicacao. - Registrar evidencias antes e depois.
- Fonte: knowledge/policies/production.md

## Validacao de backup RMAN

- Severidade de referencia: critical
- Evidencia: Finding de RMAN detectado na coleta.
- Causa provavel: - Job de backup nao executou. - Backup terminou com `FAILED`, `COMPLETED WITH ERRORS` ou `COMPLETED WITH WARNINGS`. - Caminho de backup incorreto no `.env`. - Problema de espaco, permissao, canal ou archive log.
- Orientacao: Validar se existe backup recuperavel dentro da janela definida. Se houver falha, revisar log RMAN, espaco em disco, permissao do diretorio e status dos archive logs.
- Validacao: ```bash rman target / ``` ```sql LIST BACKUP SUMMARY; LIST BACKUP OF DATABASE COMPLETED AFTER 'SYSDATE-7'; LIST ARCHIVELOG ALL COMPLETED AFTER 'SYSDATE-2'; RESTORE DATABASE VALIDATE; ```
- Fonte: knowledge/oracle/rman_validation.md

## Capacidade de tablespaces

- Severidade de referencia: warning
- Evidencia: Termos encontrados: TABLESPACE, AUTOEXTEND
- Causa provavel: - Crescimento natural do banco. - Datafiles sem autoextend ou com maxsize baixo. - Retencao alta de historico. - Processo de carga ou expurgo pendente.
- Orientacao: Antes de adicionar datafile, confirmar se os datafiles atuais ainda podem crescer e se o filesystem suporta o crescimento. Quando necessario, adicionar datafile em janela aprovada.
- Validacao: ```sql select tablespace_name, file_name, bytes/1024/1024/1024 gb, autoextensible, maxbytes/1024/1024/1024 max_gb from dba_data_files order by tablespace_name, file_name; ``` ```bash df -h ```
- Fonte: knowledge/oracle/tablespace_capacity.md

## Priority Findings

### 1. WARNING - profile_security

- Summary: 11 risky profile settings detected for profile(s): ORA_STIG_PROFILE, GSM_PROF, HORUS_PROFILE, DEFAULT. See Profiles e Seguranca for exact parameters and approved command drafts.
- Runbook: review_profile
- Requires approval: true
- Auto execute: false
- Next steps:
  - Review profile security posture and application compatibility.
  - Avoid changing profiles without confirming password policy impact.
  - The detailed Profiles section will show real profile names when an ALTER PROFILE draft can be generated safely.

### 2. INFO - index_candidates

- Summary: 15 SQL plan entries with frequent FULL TABLE ACCESS were detected for DBA review. 10 CREATE INDEX draft(s) were generated only where predicate columns could be inferred.
- Runbook: review_index_candidates
- Requires approval: true
- Auto execute: false
- Next steps:
  - Review SQL plans and predicates before proposing indexes.
  - Validate cardinality/selectivity and DML impact.
  - Prefer invisible index testing when available and safe.
  - The index diagnostics section will show SQL_ID/object-specific commands collected from the real plan entries.

## Query Improvement Recommendations

As queries de diagnostico ja foram executadas pelo agente. Abaixo ficam somente as melhorias sugeridas com base nas evidencias coletadas.

### warning - PLSQL_COST - SQL_ID 6gxvgyb9jnq8s

- Schema: MUNDIAL
- Evidence: Elapsed total 789341.73s, execucoes 1216465, avg .6489s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: Begin PKG_HOST_ACHE_INTERFACE.SHIPMENT_FOR_DELETE(:v0, :v1, :v2); End;

### warning - PLSQL_COST - SQL_ID atxpm3n1y1j7x

- Schema: MUNDIAL
- Evidence: Elapsed total 562815.62s, execucoes 104124, avg 5.4052s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: DECLARE job BINARY_INTEGER := :job;  next_date TIMESTAMP WITH TIME ZONE := :mydate;  broken BOOLEAN := FALSE;  job_name VARCHAR2(128) := :job_name;  job_subname VARCHAR2(128) := :job_subname;  job_owner VARCHAR2(128) := :job_owner;  job_start TIMESTAMP WITH TIME ZONE := :job_start;  job_scheduled_st

### warning - PLSQL_COST - SQL_ID 2sar6hj2hwuv4

- Schema: MUNDIAL
- Evidence: Elapsed total 548866.63s, execucoes 119949, avg 4.5758s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: BEGIN PKG_ORD_CO_ANALYZER_MND.JOB_ORD_CO_UPDATE; COMMIT; END;

### warning - PLSQL_COST - SQL_ID 4c1vsw3vyu7ry

- Schema: MUNDIAL
- Evidence: Elapsed total 334385.42s, execucoes 1218214933, avg .0003s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: begin PKG_PRT_PRINT.LABEL_GetPendingFile(P_PRINTER=>:P_PRINTER, cur_OUT=>:cur_OUT); end;

### warning - PLSQL_COST - SQL_ID 1n2utrc630pqt

- Schema: MUNDIAL
- Evidence: Elapsed total 261745.89s, execucoes 367946, avg .7114s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: begin PKG_SRT_DISPATCH_MUNDIAL.LABEL_INFORMATION(P_SRT_ID=>:P_SRT_ID, P_PAID=>:P_PAID, P_INDUCTION=>:P_INDUCTION, P_BARCODE=>:P_BARCODE, P_BARCODE_2=>:P_BARCODE_2, P_BARCODE_3=>:P_BARCODE_3, P_RETURN_STS=>:P_RETURN_STS, P_RETURN_MSG=>:P_RETURN_MSG); end;

### warning - PLSQL_COST - SQL_ID 292hdvad670nj

- Schema: MUNDIAL
- Evidence: Elapsed total 258795s, execucoes 1223593204, avg .0002s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: begin PKG_PRT_PRINT.LABEL_GetPendingPrint(P_PRINTER=>:P_PRINTER, cur_OUT=>:cur_OUT); end;

### warning - PLSQL_COST - SQL_ID 97zsr32cz5wj1

- Schema: MUNDIAL
- Evidence: Elapsed total 176972s, execucoes 412391, avg .4291s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample: Begin PKG_HOST_ACHE_INTERFACE.TASK_NOT_CREATED(:v0, :v1, :v2, :v3, :v4, :v5); End;

### warning - PLSQL_COST - SQL_ID fadn7uxz06nmb

- Schema: BACKUP
- Evidence: Elapsed total 142868.32s, execucoes 72, avg 1984.2822s
- Recommendation: SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.
- SQL sample:  BEGIN    SYS.KUPW$WORKER.MAIN('SYS_EXPORT_FULL_02', 'BACKUP', 0);  END;

### critical - HIGH_BUFFER_PER_EXEC - SQL_ID 3makqxt08du2d

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 8599326.75, execucoes 8, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT COW_ROMANEIO_ID, COW_CO_ID, COW_STATUS_DESCR,     coW_doca,coW_chute,COW_DATA_RECEPCAO,COW_DATA_INICIO,COW_DATA_FIN,     COW_CRACHA, COW_ONDA,COW_PRIORITY, COW_STATUS     FROM ORD_CO_ROMANEIOS_HIST_VIEW COW WHERE 1=1

### critical - HIGH_BUFFER_PER_EXEC - SQL_ID ff2h9933r9ara

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 2778384.89, execucoes 9, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: select * from (SELECT  stk_owner,stk_ua,stk_iua,stk_itm_id,stk_itm_desc,stk_itm_initials,stk_lote,stk_pos_id,stk_qty_init,stk_qty_default,stk_qty_un,stk_qty_cx,stk_qty_reser_un,stk_qty_reser_cx,stk_iua_channel,stk_ua_channel,stk_barcode,stk_type_value,stk_status_value,stk_obs,stk_reception_date,stk_

### critical - HIGH_BUFFER_PER_EXEC - SQL_ID 9x140va59b49y

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 2764423.51, execucoes 413, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT * FROM MND_EXP_MONITOR

### warning - HIGH_BUFFER_PER_EXEC - SQL_ID 44gupdrb9s0xt

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 449615, execucoes 1, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT CO.CO_wave fco_ONDA,        wav.wav_creation_date fco_DATA_CRIACAO,        wav.wav_dt_last_status_change fco_DATA_FINALIZACAO,        co.CO_tp_loadid fco_CARGA,        co.CO_tp_carrier fco_CO_tp_transportadora,        co.CO_cust_add_region fco_co_estado,        co.CO_chute fco_chute,        c

### warning - HIGH_BUFFER_PER_EXEC - SQL_ID cghmjrjmptwjt

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 426294, execucoes 1, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT CO.CO_wave fco_ONDA,        wav.wav_creation_date fco_DATA_CRIACAO,        wav.wav_dt_last_status_change fco_DATA_FINALIZACAO,        co.CO_tp_loadid fco_CARGA,        co.CO_tp_carrier fco_CO_tp_transportadora,        co.CO_cust_add_region fco_co_estado,        co.CO_chute fco_chute,        c

### warning - HIGH_BUFFER_PER_EXEC - SQL_ID 0mptzr70nuxbk

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 423223.37, execucoes 217, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: select count(*) from (SELECT  null,pos_id_external,pos_status,stk_itm_id,stk_itm_txt,stk_initials,stk_meu_id,stk_lote,stk_qty,stk_barcode,stk_qty_per_box,stk_qty_box,stk_en_id,pos_num_uas,pos_capacity,stk_ua_pos_in_chanel,stk_local,stk_iua_id  FROM MND_LM_POS_ALL WHERE 1 = 1 )

### warning - HIGH_BUFFER_PER_EXEC - SQL_ID 53du2h0h4dnuf

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 423210.54, execucoes 212, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT  null,pos_id_external,pos_status,stk_itm_id,stk_itm_txt,stk_initials,stk_meu_id,stk_lote,stk_qty,stk_barcode,stk_qty_per_box,stk_qty_box,stk_en_id,pos_num_uas,pos_capacity,stk_ua_pos_in_chanel,stk_local,stk_iua_id  FROM MND_LM_POS_ALL WHERE 1 = 1

### warning - HIGH_BUFFER_PER_EXEC - SQL_ID 6x89j6ahqk2bg

- Schema: MUNDIAL
- Evidence: Buffer gets por execucao 423083, execucoes 1, disk reads 0
- Recommendation: Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.
- SQL sample: SELECT fco_co_ext_ref,fco_co_ext_ref,                        fco_col_id,        fco_col_position,        fco_itm_id,        fco_itm_desc,        fco_itm_initials,        fco_col_lote,        fco_col_qty,        fco_col_qty_reser,        fco_col_qty_picked,        fco_qty_std,        fco_cx_requested

### critical - HIGH_ELAPSED_PER_EXEC - SQL_ID 3makqxt08du2d

- Schema: MUNDIAL
- Evidence: Elapsed medio 69.7787s, execucoes 8, CPU total 546.59s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: SELECT COW_ROMANEIO_ID, COW_CO_ID, COW_STATUS_DESCR,     coW_doca,coW_chute,COW_DATA_RECEPCAO,COW_DATA_INICIO,COW_DATA_FIN,     COW_CRACHA, COW_ONDA,COW_PRIORITY, COW_STATUS     FROM ORD_CO_ROMANEIOS_HIST_VIEW COW WHERE 1=1

### critical - HIGH_ELAPSED_PER_EXEC - SQL_ID 9x140va59b49y

- Schema: MUNDIAL
- Evidence: Elapsed medio 30.5606s, execucoes 413, CPU total 11438.94s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: SELECT * FROM MND_EXP_MONITOR

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID ff2h9933r9ara

- Schema: MUNDIAL
- Evidence: Elapsed medio 27.5506s, execucoes 9, CPU total 243.72s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: select * from (SELECT  stk_owner,stk_ua,stk_iua,stk_itm_id,stk_itm_desc,stk_itm_initials,stk_lote,stk_pos_id,stk_qty_init,stk_qty_default,stk_qty_un,stk_qty_cx,stk_qty_reser_un,stk_qty_reser_cx,stk_iua_channel,stk_ua_channel,stk_barcode,stk_type_value,stk_status_value,stk_obs,stk_reception_date,stk_

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID 068f6s4qskvkb

- Schema: BACKUP
- Evidence: Elapsed medio 18.2776s, execucoes 1, CPU total 17.95s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: CREATE TABLE "BACKUP"."ET$0177CD350001"     ( "CO_ID",   "CO_EXT_REF",   "CO_TYPE",   "CO_STATUS_VALUE",   "CO_TYPE_VALUE",   "CO_PRIORITY",   "CO_RECEPTION_DATE",   "CO_DATE",   "CO_INIT_DATE",   "CO_CLIENT_ID",   "CO_CLIENT_DESCR",   "CO_CARRIER_ID",   "CO_OWNER_ID",   "CO_COMMENT_1",   "CO_COMMEN

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID 0sz178anc7jrp

- Schema: BACKUP
- Evidence: Elapsed medio 18.1518s, execucoes 1, CPU total 17.88s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: CREATE TABLE "BACKUP"."ET$010455A00001"     ( "CO_ID",   "CO_EXT_REF",   "CO_TYPE",   "CO_STATUS_VALUE",   "CO_TYPE_VALUE",   "CO_PRIORITY",   "CO_RECEPTION_DATE",   "CO_DATE",   "CO_INIT_DATE",   "CO_CLIENT_ID",   "CO_CLIENT_DESCR",   "CO_CARRIER_ID",   "CO_OWNER_ID",   "CO_COMMENT_1",   "CO_COMMEN

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID crdg38y04qtak

- Schema: BACKUP
- Evidence: Elapsed medio 17.6848s, execucoes 1, CPU total 17.42s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: CREATE TABLE "BACKUP"."ET$014092ED0001"     ( "CO_ID",   "CO_EXT_REF",   "CO_TYPE",   "CO_STATUS_VALUE",   "CO_TYPE_VALUE",   "CO_PRIORITY",   "CO_RECEPTION_DATE",   "CO_DATE",   "CO_INIT_DATE",   "CO_CLIENT_ID",   "CO_CLIENT_DESCR",   "CO_CARRIER_ID",   "CO_OWNER_ID",   "CO_COMMENT_1",   "CO_COMMEN

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID cy2tjcz8tv8zd

- Schema: BACKUP
- Evidence: Elapsed medio 16.8906s, execucoes 1, CPU total 16.19s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: SELECT /*+all_rows*/ SYS_XMLGEN(VALUE(KU$), XMLFORMAT.createFormat2('TABLE_T', '7')), KU$.OBJ_NUM ,KU$.ANC_OBJ.NAME ,KU$.ANC_OBJ.OWNER_NAME ,KU$.ANC_OBJ.TYPE_NAME ,KU$.BASE_OBJ.NAME ,KU$.BASE_OBJ.OWNER_NAME ,KU$.BASE_OBJ.TYPE_NAME ,KU$.SPARE1 ,KU$.XMLSCHEMACOLS ,KU$.SCHEMA_OBJ.NAME ,KU$.SCHEMA_OBJ.N

### warning - HIGH_ELAPSED_PER_EXEC - SQL_ID 4agxk3g8am9p1

- Schema: BACKUP
- Evidence: Elapsed medio 16.7788s, execucoes 1, CPU total 16.3s
- Recommendation: Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.
- SQL sample: SELECT /*+all_rows*/ SYS_XMLGEN(VALUE(KU$), XMLFORMAT.createFormat2('TABLE_T', '7')), KU$.OBJ_NUM ,KU$.ANC_OBJ.NAME ,KU$.ANC_OBJ.OWNER_NAME ,KU$.ANC_OBJ.TYPE_NAME ,KU$.BASE_OBJ.NAME ,KU$.BASE_OBJ.OWNER_NAME ,KU$.BASE_OBJ.TYPE_NAME ,KU$.SPARE1 ,KU$.XMLSCHEMACOLS ,KU$.SCHEMA_OBJ.NAME ,KU$.SCHEMA_OBJ.N

### info - HIGH_EXECUTIONS - SQL_ID 292hdvad670nj

- Schema: MUNDIAL
- Evidence: Execucoes 1223593549, elapsed total 258795.08s, buffer gets 373
- Recommendation: SQL muito chamado. Avaliar cache na aplicacao, reducao de chamadas repetitivas, batch processing e binds. Pequenos ganhos podem ter alto impacto pelo volume.
- SQL sample: begin PKG_PRT_PRINT.LABEL_GetPendingPrint(P_PRINTER=>:P_PRINTER, cur_OUT=>:cur_OUT); end;

## Index Creation Recommendations

O agente agrega recomendacoes por tabela e lista de colunas, evitando sugerir o mesmo indice para varios SQL_IDs com o mesmo padrao. O CREATE INDEX so aparece quando nao foi encontrado indice valido e visivel com a mesma lista inicial de colunas. Validar seletividade, estatisticas, indices existentes e impacto em DML antes da aprovacao.

### INDEX - MUNDIAL.INV_UA_UAS - SQL_ID(s) 8yhzku5uv3fu9

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: UA_REF_EXT
- Aggregated executions: 31949
- Aggregated buffer gets: 4113066812
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'INV_UA_UAS'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'INV_UA_UAS'
  and column_name in ('UA_REF_EXT')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_1 ON MUNDIAL.INV_UA_UAS (UA_REF_EXT) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.ORD_CO_CUSTOMER_ORDERS - SQL_ID(s) cp7cmq49j9qrg

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: CO_STATUS_VALUE
- Aggregated executions: 16614
- Aggregated buffer gets: 1309605188
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'ORD_CO_CUSTOMER_ORDERS'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'ORD_CO_CUSTOMER_ORDERS'
  and column_name in ('CO_STATUS_VALUE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_ORD_CO_CUSTOMER__2 ON MUNDIAL.ORD_CO_CUSTOMER_ORDERS (CO_STATUS_VALUE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.ORD_WAV_WAVES - SQL_ID(s) 9x140va59b49y

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: WAV_STATUS_VALUE
- Aggregated executions: 413
- Aggregated buffer gets: 1141706908
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'ORD_WAV_WAVES'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'ORD_WAV_WAVES'
  and column_name in ('WAV_STATUS_VALUE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_3 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.ORD_CO_CUSTOMER_ORDERS - SQL_ID(s) 9y8uzx01wbn93

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: CO_STATUS_VALUE
- Aggregated executions: 12813
- Aggregated buffer gets: 1015867611
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'ORD_CO_CUSTOMER_ORDERS'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'ORD_CO_CUSTOMER_ORDERS'
  and column_name in ('CO_STATUS_VALUE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_ORD_CO_CUSTOMER__4 ON MUNDIAL.ORD_CO_CUSTOMER_ORDERS (CO_STATUS_VALUE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.ORD_WAV_WAVES - SQL_ID(s) cff05famb0aqd

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: WAV_STATUS_VALUE
- Aggregated executions: 16161
- Aggregated buffer gets: 1009742831
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'ORD_WAV_WAVES'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'ORD_WAV_WAVES'
  and column_name in ('WAV_STATUS_VALUE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_5 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.MND_WAL_WAV_LOAD - SQL_ID(s) cff05famb0aqd

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: WAL_DT_LAST_UPDATE
- Aggregated executions: 16161
- Aggregated buffer gets: 1009742831
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'MND_WAL_WAV_LOAD'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'MND_WAL_WAV_LOAD'
  and column_name in ('WAL_DT_LAST_UPDATE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_MND_WAL_WAV_LOAD_6 ON MUNDIAL.MND_WAL_WAV_LOAD (WAL_DT_LAST_UPDATE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.HOST_TKD_H_TASK_DETAIL - SQL_ID(s) 1cz92p8pwwyfa

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: TKD_LAST_UPDATE
- Aggregated executions: 67162
- Aggregated buffer gets: 955534466
- Aggregated disk reads: 101
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'HOST_TKD_H_TASK_DETAIL'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'HOST_TKD_H_TASK_DETAIL'
  and column_name in ('TKD_LAST_UPDATE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_HOST_TKD_H_TASK__7 ON MUNDIAL.HOST_TKD_H_TASK_DETAIL (TKD_LAST_UPDATE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.ORD_WAV_WAVES - SQL_ID(s) 0u8f9rutjta39

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: WAV_STATUS_VALUE
- Aggregated executions: 7040
- Aggregated buffer gets: 687436106
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'ORD_WAV_WAVES'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'ORD_WAV_WAVES'
  and column_name in ('WAV_STATUS_VALUE')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_ORD_WAV_WAVES_8 ON MUNDIAL.ORD_WAV_WAVES (WAV_STATUS_VALUE) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.INV_UA_UAS - SQL_ID(s) fbfv84um8h8x2

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: UA_BARCODE, UA_REF_EXT
- Aggregated executions: 3764
- Aggregated buffer gets: 612660119
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'INV_UA_UAS'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'INV_UA_UAS'
  and column_name in ('UA_BARCODE','UA_REF_EXT')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_9 ON MUNDIAL.INV_UA_UAS (UA_BARCODE, UA_REF_EXT) ONLINE;
------------------------------------------------------------

### INDEX - MUNDIAL.INV_UA_UAS - SQL_ID(s) ck75uhy8u3jyj

- Evidence: FULL TABLE ACCESS with predicate columns inferred from execution plan. Validate selectivity, existing indexes and DML impact before approval.
- Risco de revisao: REVISAO
- Columns inferred: UA_BARCODE, UA_REF_EXT
- Aggregated executions: 3751
- Aggregated buffer gets: 610544325
- Aggregated disk reads: 0
- Existing indexes on table:
- Nenhum indice existente foi listado para esta tabela em DBA_INDEXES/DBA_IND_COLUMNS.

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
where i.table_owner = 'MUNDIAL'
  and i.table_name = 'INV_UA_UAS'
group by i.owner, i.index_name, i.status, i.visibility
order by i.index_name;

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = 'MUNDIAL'
  and table_name = 'INV_UA_UAS'
  and column_name in ('UA_BARCODE','UA_REF_EXT')
order by column_name;
------------------------------------------------------------

COMANDO:
------------------------------------------------------------
-- SUGERIDO APOS VALIDACAO DBA
CREATE INDEX MUNDIAL.IX_DBA_INV_UA_UAS_10 ON MUNDIAL.INV_UA_UAS (UA_BARCODE, UA_REF_EXT) ONLINE;
------------------------------------------------------------

