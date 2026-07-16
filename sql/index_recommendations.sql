set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

with plan_pred as (
  select p.object_owner,
         p.object_name,
         p.sql_id,
         max(nvl(s.executions,0)) executions,
         max(nvl(s.buffer_gets,0)) buffer_gets,
         max(nvl(s.disk_reads,0)) disk_reads,
         max(nvl(p.access_predicates,'') || ' ' || nvl(p.filter_predicates,'')) predicates
  from v$sql_plan p
  join v$sql s on s.sql_id = p.sql_id
  where p.operation = 'TABLE ACCESS'
    and p.options = 'FULL'
    and p.object_owner not in ('SYS','SYSTEM','SYSMAN','DBSNMP','XDB','MDSYS','CTXSYS','ORDSYS')
    and p.object_name is not null
    and nvl(s.executions,0) > 0
    and (p.access_predicates is not null or p.filter_predicates is not null)
  group by p.object_owner, p.object_name, p.sql_id
),
predicate_columns as (
  select object_owner,
         object_name,
         sql_id,
         executions,
         buffer_gets,
         disk_reads,
         level column_position,
         replace(
           regexp_replace(
             regexp_substr(predicates, '"[^"]+"\s*(=|<|>|LIKE|BETWEEN|IN)', 1, level, 'i'),
             '\s*(=|<|>|LIKE|BETWEEN|IN).*$', '', 1, 0, 'i'
           ),
           '"',
           ''
         ) column_name
  from plan_pred
  connect by prior sql_id = sql_id
         and prior object_owner = object_owner
         and prior object_name = object_name
         and prior sys_guid() is not null
         and level <= regexp_count(predicates, '"[^"]+"\s*(=|<|>|LIKE|BETWEEN|IN)', 1, 'i')
),
clean_columns as (
  select pc.object_owner,
         pc.object_name,
         pc.sql_id,
         pc.executions,
         pc.buffer_gets,
         pc.disk_reads,
         pc.column_name,
         min(pc.column_position) column_position
  from predicate_columns pc
  join dba_tab_columns c
    on c.owner = pc.object_owner
   and c.table_name = pc.object_name
   and c.column_name = pc.column_name
  where pc.column_name is not null
  group by pc.object_owner,
           pc.object_name,
           pc.sql_id,
           pc.executions,
           pc.buffer_gets,
           pc.disk_reads,
           pc.column_name
),
sql_candidate as (
  select object_owner,
         object_name,
         sql_id,
         max(executions) executions,
         max(buffer_gets) buffer_gets,
         max(disk_reads) disk_reads,
         listagg(column_name, ', ') within group (order by column_position, column_name) columns
  from clean_columns
  group by object_owner, object_name, sql_id
  having count(*) between 1 and 4
),
candidate as (
  select object_owner,
         object_name,
         columns,
         min(sql_id) keep (dense_rank first order by buffer_gets desc) primary_sql_id,
         sum(executions) executions,
         sum(buffer_gets) buffer_gets,
         sum(disk_reads) disk_reads,
         count(*) sql_count
  from sql_candidate
  where columns is not null
  group by object_owner, object_name, columns
),
existing_index_columns as (
  select ic.index_owner,
         ic.table_owner,
         ic.table_name,
         ic.index_name,
         listagg(ic.column_name, ', ') within group (order by ic.column_position) index_columns
  from dba_ind_columns ic
  join dba_indexes i
    on i.owner = ic.index_owner
   and i.index_name = ic.index_name
   and i.table_owner = ic.table_owner
   and i.table_name = ic.table_name
  where i.status = 'VALID'
    and i.visibility = 'VISIBLE'
    and ic.column_position <= 4
  group by ic.index_owner, ic.table_owner, ic.table_name, ic.index_name
),
new_candidate as (
  select c.*
  from candidate c
  where not exists (
    select 1
    from existing_index_columns e
    where e.table_owner = c.object_owner
      and e.table_name = c.object_name
      and (e.index_columns = c.columns or e.index_columns like c.columns || ', %')
  )
),
ranked_candidate as (
  select row_number() over (order by buffer_gets desc) rank_no,
         object_owner,
         object_name,
         primary_sql_id,
         executions,
         buffer_gets,
         disk_reads,
         columns,
         sql_count
  from new_candidate
),
recommendation as (
  select rank_no,
         object_owner,
         object_name,
         primary_sql_id,
         case
           when regexp_like(columns, '(^|, )(.*_STATUS|.*STATUS.*|.*_TYPE|.*TYPE.*|.*_FLAG|.*FLAG.*|.*_QTY|.*QTY.*)(,|$)', 'i') then 'ALTO'
           when regexp_like(columns, '(^|, )(.*_LOTE|.*LOTE.*|.*_DATE|.*DATE.*|.*_DT_|.*DT.*)(,|$)', 'i') then 'MEDIO'
           else 'REVISAO'
         end risk_level,
         case
           when regexp_like(columns, '(^|, )(.*_STATUS|.*STATUS.*|.*_TYPE|.*TYPE.*|.*_FLAG|.*FLAG.*|.*_QTY|.*QTY.*)(,|$)', 'i') then
             'Coluna com possivel baixa seletividade detectada. Validar cardinalidade, histograma e impacto em DML antes da aprovacao.'
           when regexp_like(columns, '(^|, )(.*_LOTE|.*LOTE.*|.*_DATE|.*DATE.*|.*_DT_|.*DT.*)(,|$)', 'i') then
             'Predicado com data/lote detectado. Validar seletividade por faixa e se particionamento ou reescrita da query e mais adequado.'
           else
             'Revisar seletividade, indices existentes, clustering factor e impacto em DML antes da aprovacao.'
         end risk_reason,
         executions,
         buffer_gets,
         disk_reads,
         columns,
         sql_count
  from ranked_candidate
  where rank_no <= 10
),
existing_index_detail as (
  select r.rank_no,
         i.owner index_owner,
         i.table_owner,
         i.table_name,
         i.index_name,
         i.uniqueness,
         i.status,
         i.visibility,
         nvl(i.distinct_keys, 0) distinct_keys,
         nvl(i.clustering_factor, 0) clustering_factor,
         listagg(ic.column_name, ', ') within group (order by ic.column_position) index_columns
  from recommendation r
  join dba_indexes i
    on i.table_owner = r.object_owner
   and i.table_name = r.object_name
  join dba_ind_columns ic
    on ic.index_owner = i.owner
   and ic.index_name = i.index_name
   and ic.table_owner = i.table_owner
   and ic.table_name = i.table_name
  where ic.column_position <= 8
  group by r.rank_no,
           i.owner,
           i.table_owner,
           i.table_name,
           i.index_name,
           i.uniqueness,
           i.status,
           i.visibility,
           nvl(i.distinct_keys, 0),
           nvl(i.clustering_factor, 0)
)
select output_line
from (
  select rank_no sort_rank,
         1 sort_type,
         'INDEX_RECOMMENDATION|' ||
         rank_no || '|' ||
         object_owner || '|' ||
         object_name || '|' ||
         primary_sql_id ||
         case when sql_count > 1 then ' (+' || (sql_count - 1) || ' related)' else '' end || '|' ||
         executions || '|' ||
         buffer_gets || '|' ||
         disk_reads || '|' ||
         columns || '|' ||
         'CREATE INDEX ' || object_owner || '.IX_DBA_' || substr(object_name, 1, 16) || '_' || rank_no ||
         ' ON ' || object_owner || '.' || object_name || ' (' || columns || ') ONLINE;' || '|' ||
         'Risco ' || risk_level || ': ' || risk_reason || ' ' ||
         sql_count || ' SQL_ID(s) com FULL TABLE ACCESS usam essas colunas de predicado. Nenhum indice valido e visivel foi encontrado com essa mesma lista inicial de colunas. Validar seletividade, indices existentes, estatisticas e impacto em DML antes da aprovacao.' output_line
  from recommendation
  union all
  select rank_no sort_rank,
         2 sort_type,
         'INDEX_EXISTING|' ||
         rank_no || '|' ||
         index_owner || '|' ||
         table_name || '|' ||
         index_name || '|' ||
         uniqueness || '|' ||
         status || '|' ||
         visibility || '|' ||
         distinct_keys || '|' ||
         clustering_factor || '|' ||
         index_columns output_line
  from existing_index_detail
)
order by sort_rank, sort_type, output_line;

exit
