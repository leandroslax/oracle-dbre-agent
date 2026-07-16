set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'TABLESPACE_FRAGMENTATION|' ||
       tablespace_name || '|' ||
       free_chunks || '|' ||
       to_char(total_free_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(largest_free_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(fragmentation_pct, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       case
         when fragmentation_pct >= 70 and free_chunks >= 20 then 'HIGH'
         when fragmentation_pct >= 40 and free_chunks >= 10 then 'MEDIUM'
         else 'LOW'
       end
from (
  select tablespace_name,
         count(*) free_chunks,
         round(sum(bytes) / 1024 / 1024 / 1024, 2) total_free_gb,
         round(max(bytes) / 1024 / 1024 / 1024, 2) largest_free_gb,
         round((1 - (max(bytes) / nullif(sum(bytes), 0))) * 100, 2) fragmentation_pct
  from dba_free_space
  group by tablespace_name
)
order by fragmentation_pct desc, free_chunks desc;

exit
