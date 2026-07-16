set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'ORACLE_MEMORY|' ||
       round(max(case when name = 'sga_target' then to_number(value) end) / 1024 / 1024) || '|' ||
       round(max(case when name = 'sga_max_size' then to_number(value) end) / 1024 / 1024) || '|' ||
       round(max(case when name = 'pga_aggregate_target' then to_number(value) end) / 1024 / 1024) || '|' ||
       round(max(case when name = 'memory_target' then to_number(value) end) / 1024 / 1024) || '|' ||
       round(max(case when name = 'memory_max_target' then to_number(value) end) / 1024 / 1024)
from v$parameter
where name in (
  'sga_target',
  'sga_max_size',
  'pga_aggregate_target',
  'memory_target',
  'memory_max_target'
);

exit
