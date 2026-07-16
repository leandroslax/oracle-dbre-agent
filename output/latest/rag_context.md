# Base de Conhecimento DBRE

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
