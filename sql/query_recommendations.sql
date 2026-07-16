set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select *
from (
  select 'QUERY_REC|' ||
         sql_id || '|' ||
         parsing_schema_name || '|' ||
         'PLSQL_COST' || '|' ||
         'warning' || '|' ||
         'Elapsed total ' || round(elapsed_time/1000000,2) || 's, execucoes ' || executions || ', avg ' || round(elapsed_time/nullif(executions,0)/1000000,4) || 's' || '|' ||
         'SQL_ID representa chamada PL/SQL. Melhorar procedure/package interna: reduzir loops, commits frequentes, consultas repetitivas e instrumentar modulo/acao com DBMS_APPLICATION_INFO.' || '|' ||
         replace(replace(substr(sql_text,1,300), chr(10), ' '), '|', '/')
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and executions > 0
    and regexp_like(sql_text, '^[[:space:]]*(begin|declare)', 'i')
  order by elapsed_time desc
)
where rownum <= 8;

select *
from (
  select 'QUERY_REC|' ||
         sql_id || '|' ||
         parsing_schema_name || '|' ||
         'HIGH_BUFFER_PER_EXEC' || '|' ||
         case when buffer_gets/nullif(executions,0) >= 1000000 then 'critical' else 'warning' end || '|' ||
         'Buffer gets por execucao ' || round(buffer_gets/nullif(executions,0),2) || ', execucoes ' || executions || ', disk reads ' || disk_reads || '|' ||
         'Validar plano e predicados. Se houver FULL TABLE SCAN seletivo, avaliar indice nas colunas de filtro/join. Se estimativa divergir da realidade, atualizar estatisticas/histogramas.' || '|' ||
         replace(replace(substr(sql_text,1,300), chr(10), ' '), '|', '/')
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and executions > 0
    and buffer_gets/nullif(executions,0) >= 100000
    and not regexp_like(sql_text, '^[[:space:]]*(begin|declare)', 'i')
  order by buffer_gets/nullif(executions,0) desc
)
where rownum <= 10;

select *
from (
  select 'QUERY_REC|' ||
         sql_id || '|' ||
         parsing_schema_name || '|' ||
         'HIGH_ELAPSED_PER_EXEC' || '|' ||
         case when elapsed_time/nullif(executions,0)/1000000 >= 30 then 'critical' else 'warning' end || '|' ||
         'Elapsed medio ' || round(elapsed_time/nullif(executions,0)/1000000,4) || 's, execucoes ' || executions || ', CPU total ' || round(cpu_time/1000000,2) || 's' || '|' ||
         'Priorizar tuning deste SQL_ID. Verificar plano, binds, cardinalidade, waits, estatisticas e desenho da query. Avaliar rewrite antes de criar indice.' || '|' ||
         replace(replace(substr(sql_text,1,300), chr(10), ' '), '|', '/')
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and executions > 0
    and elapsed_time/nullif(executions,0)/1000000 >= 5
    and not regexp_like(sql_text, '^[[:space:]]*(begin|declare)', 'i')
  order by elapsed_time/nullif(executions,0) desc
)
where rownum <= 10;

select *
from (
  select 'QUERY_REC|' ||
         sql_id || '|' ||
         parsing_schema_name || '|' ||
         'HIGH_EXECUTIONS' || '|' ||
         'info' || '|' ||
         'Execucoes ' || executions || ', elapsed total ' || round(elapsed_time/1000000,2) || 's, buffer gets ' || buffer_gets || '|' ||
         'SQL muito chamado. Avaliar cache na aplicacao, reducao de chamadas repetitivas, batch processing e binds. Pequenos ganhos podem ter alto impacto pelo volume.' || '|' ||
         replace(replace(substr(sql_text,1,300), chr(10), ' '), '|', '/')
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and executions >= 10000
  order by executions desc
)
where rownum <= 10;

select *
from (
  select 'QUERY_REC|' ||
         s.sql_id || '|' ||
         s.parsing_schema_name || '|' ||
         'FULL_SCAN_REVIEW' || '|' ||
         case when s.buffer_gets >= 10000000 then 'warning' else 'info' end || '|' ||
         'FULL TABLE ACCESS em ' || p.object_owner || '.' || p.object_name || ', buffer gets ' || s.buffer_gets || ', execucoes ' || s.executions || '|' ||
         'Revisar se o full scan e esperado. Se objeto grande e predicado seletivo, avaliar indice baseado em predicados reais. Se full scan for intencional, manter sem acao.' || '|' ||
         replace(replace(substr(s.sql_text,1,300), chr(10), ' '), '|', '/')
  from v$sql s
  join v$sql_plan p on p.sql_id = s.sql_id
  where s.parsing_schema_name not in ('SYS','SYSTEM')
    and p.operation = 'TABLE ACCESS'
    and p.options = 'FULL'
    and p.object_owner not in ('SYS','SYSTEM','SYSMAN','DBSNMP','XDB','MDSYS','CTXSYS','ORDSYS')
    and p.object_name is not null
    and s.executions > 0
  order by s.buffer_gets desc
)
where rownum <= 15;

select *
from (
  select 'QUERY_REC|' ||
         sql_id || '|' ||
         parsing_schema_name || '|' ||
         'MULTIPLE_CHILD_CURSORS' || '|' ||
         'warning' || '|' ||
         'Child cursors ' || count(*) || ', planos distintos ' || count(distinct plan_hash_value) || '|' ||
         'Investigar bind peeking/adaptive cursor sharing, parametros de sessao diferentes ou tipos de bind inconsistentes. Padronizar binds e revisar estatisticas.' || '|' ||
         'N/A'
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
  group by sql_id, parsing_schema_name
  having count(*) >= 5 or count(distinct plan_hash_value) >= 3
  order by count(*) desc
)
where rownum <= 10;

exit
