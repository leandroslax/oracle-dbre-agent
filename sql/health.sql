set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'DATABASE|' ||
       name || '|' ||
       open_mode || '|' ||
       database_role || '|' ||
       log_mode
from v$database;

select 'INSTANCE|' ||
       instance_name || '|' ||
       host_name || '|' ||
       version || '|' ||
       status || '|' ||
       database_status
from v$instance;

select 'INVALID_OBJECTS|' || count(*)
from dba_objects
where status <> 'VALID'
  and owner not in ('SYS','SYSTEM');

select 'INVALID_OBJECT_DETAIL|' ||
       owner || '|' ||
       object_type || '|' ||
       object_name || '|' ||
       nvl(to_char(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS'), 'N/A')
from (
  select owner,
         object_type,
         object_name,
         last_ddl_time
  from dba_objects
  where status <> 'VALID'
    and owner not in ('SYS','SYSTEM')
  order by owner, object_type, object_name
)
where rownum <= 100;

exit
