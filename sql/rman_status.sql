set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'RMAN_LAST_BACKUP_AGE|' ||
       nvl(to_char(round((sysdate - max(end_time)) * 24, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,'), '999999')
from v$rman_status
where operation = 'BACKUP'
  and end_time is not null
  and status = 'COMPLETED';

select 'RMAN_LAST_SUCCESS|' ||
       nvl(to_char(max(end_time), 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       nvl(to_char(round((sysdate - max(end_time)) * 24, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,'), '999999')
from v$rman_status
where operation = 'BACKUP'
  and end_time is not null
  and status = 'COMPLETED';

select 'RMAN_RECENT_BAD_STATUS_COUNT|' ||
       count(*)
from v$rman_status
where start_time > sysdate - 7
  and operation in ('BACKUP','RESTORE','DUPLICATE')
  and end_time is not null
  and status <> 'COMPLETED';

select 'RMAN_LAST_BAD_STATUS|' ||
       nvl(to_char(max(end_time) keep (dense_rank last order by end_time), 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       nvl(max(status) keep (dense_rank last order by end_time), 'N/A') || '|' ||
       nvl(max(operation) keep (dense_rank last order by end_time), 'N/A') || '|' ||
       nvl(max(object_type) keep (dense_rank last order by end_time), 'N/A')
from v$rman_status
where start_time > sysdate - 7
  and operation in ('BACKUP','RESTORE','DUPLICATE')
  and end_time is not null
  and status <> 'COMPLETED';

select 'RMAN_STATUS|' ||
       session_recid || '|' ||
       session_stamp || '|' ||
       to_char(start_time, 'YYYY-MM-DD HH24:MI:SS') || '|' ||
       nvl(to_char(end_time, 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       operation || '|' ||
       object_type || '|' ||
       status || '|' ||
       nvl(output_device_type, 'N/A') || '|' ||
       nvl(to_char(mbytes_processed), '0')
from v$rman_status
where start_time > sysdate - 7
  and operation in ('BACKUP','RMAN','RESTORE','DUPLICATE')
order by start_time desc;

select 'RMAN_LAST_BY_TYPE|' ||
       nvl(object_type, 'N/A') || '|' ||
       nvl(to_char(max(end_time), 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       nvl(max(status) keep (dense_rank last order by end_time), 'N/A') || '|' ||
       nvl(to_char(round((sysdate - max(end_time))*24, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,'), '999999')
from v$rman_status
where operation = 'BACKUP'
  and end_time is not null
group by nvl(object_type, 'N/A')
order by max(end_time) desc;

select 'RMAN_RESTORE_VALIDATE|' ||
       nvl(to_char(max(end_time), 'YYYY-MM-DD HH24:MI:SS'), 'N/A') || '|' ||
       nvl(max(status) keep (dense_rank last order by end_time), 'N/A') || '|' ||
       nvl(to_char(round((sysdate - max(end_time))*24, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,'), '999999')
from v$rman_status
where start_time > sysdate - 90
  and operation in ('RESTORE','VALIDATE')
  and end_time is not null;

exit
