set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'INDEX_CANDIDATE|' ||
       rownum || '|' ||
       object_owner || '|' ||
       object_name || '|' ||
       operation || ' ' || options || '|' ||
       sql_id || '|' ||
       executions || '|' ||
       buffer_gets || '|' ||
       disk_reads
from (
  select p.object_owner, p.object_name, p.operation, p.options, p.sql_id,
         max(nvl(s.executions,0)) executions,
         max(nvl(s.buffer_gets,0)) buffer_gets,
         max(nvl(s.disk_reads,0)) disk_reads
  from v$sql_plan p
  join v$sql s on s.sql_id = p.sql_id
  where p.operation = 'TABLE ACCESS'
    and p.options = 'FULL'
    and p.object_owner not in ('SYS','SYSTEM','SYSMAN','DBSNMP','XDB','MDSYS','CTXSYS','ORDSYS')
    and p.object_name is not null
    and nvl(s.executions,0) > 0
  group by p.object_owner, p.object_name, p.operation, p.options, p.sql_id
  order by max(nvl(s.buffer_gets,0)) desc
)
where rownum <= 15;

exit
