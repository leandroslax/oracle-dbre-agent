set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'DATABASE_OVERVIEW|' ||
       name || '|' ||
       nvl(to_char(created, 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       log_mode || '|' ||
       open_mode || '|' ||
       database_role
from v$database;

select 'INSTANCE_OVERVIEW|' ||
       instance_name || '|' ||
       host_name || '|' ||
       version || '|' ||
       status || '|' ||
       nvl(to_char(startup_time, 'YYYY-MM-DD HH24:MI:SS'), 'N/A')
from v$instance;

select 'RESOURCE_LIMIT|' ||
       'processes' || '|' ||
       total_utilizado || '|' ||
       max_utilization || '|' ||
       parametro || '|' ||
       to_char(round((total_utilizado / parametro) * 100, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select c.instance_name,
         count(a.inst_id) total_utilizado,
         max(l.max_utilization) max_utilization,
         to_number(max(b.value)) parametro
  from gv$process a
  join gv$parameter b on b.inst_id = a.inst_id and b.name = 'processes'
  join gv$instance c on c.inst_id = a.inst_id
  join gv$resource_limit l on l.inst_id = c.inst_id and l.resource_name = 'processes'
  group by c.instance_name
)
order by instance_name;

select 'RESOURCE_LIMIT|' ||
       'sessions' || '|' ||
       total_utilizado || '|' ||
       max_utilization || '|' ||
       parametro || '|' ||
       to_char(round((total_utilizado / parametro) * 100, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select c.instance_name,
         count(a.inst_id) total_utilizado,
         max(l.max_utilization) max_utilization,
         to_number(max(b.value)) parametro
  from gv$session a
  join gv$parameter b on b.inst_id = a.inst_id and b.name = 'sessions'
  join gv$instance c on c.inst_id = a.inst_id
  join gv$resource_limit l on l.inst_id = c.inst_id and l.resource_name = 'sessions'
  group by c.instance_name
)
order by instance_name;

exit
