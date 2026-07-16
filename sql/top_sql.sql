set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'TOPSQL_ELAPSED|' ||
       rownum || '|' ||
       sql_id || '|' ||
       executions || '|' ||
       to_char(round(elapsed_time/1000000,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(round(cpu_time/1000000,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       buffer_gets || '|' ||
       disk_reads || '|' ||
       parsing_schema_name || '|' ||
       replace(replace(substr(sql_text,1,500), chr(10), ' '), '|', '/')
from (
  select sql_id, executions, elapsed_time, cpu_time, buffer_gets, disk_reads,
         parsing_schema_name, sql_text
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and sql_text not like '%TOPSQL_ELAPSED%'
  order by elapsed_time desc
)
where rownum <= 10;

select 'TOPSQL_BUFFER|' ||
       rownum || '|' ||
       sql_id || '|' ||
       executions || '|' ||
       to_char(round(elapsed_time/1000000,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(round(cpu_time/1000000,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       buffer_gets || '|' ||
       disk_reads || '|' ||
       parsing_schema_name || '|' ||
       replace(replace(substr(sql_text,1,500), chr(10), ' '), '|', '/')
from (
  select sql_id, executions, elapsed_time, cpu_time, buffer_gets, disk_reads,
         parsing_schema_name, sql_text
  from v$sql
  where parsing_schema_name not in ('SYS','SYSTEM')
    and sql_text not like '%TOPSQL_BUFFER%'
  order by buffer_gets desc
)
where rownum <= 10;

exit
