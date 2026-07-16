set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'LOCK|' ||
       s.sid || '|' ||
       nvl(s.username, 'N/A') || '|' ||
       s.blocking_session || '|' ||
       round(s.seconds_in_wait/60,2) || '|' ||
       replace(nvl(s.event, 'N/A'), '|', '/')
from v$session s
where s.blocking_session is not null
  and s.seconds_in_wait >= 60;

exit
