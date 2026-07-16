set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'WAIT_EVENT|' ||
       rank_no || '|' ||
       event || '|' ||
       wait_class || '|' ||
       to_char(total_waits) || '|' ||
       to_char(round(time_waited/100, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(round(average_wait/100, 4), 'FM999999990D0000', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select row_number() over (order by time_waited desc) rank_no,
         event,
         wait_class,
         total_waits,
         time_waited,
         average_wait
  from v$system_event
  where wait_class <> 'Idle'
    and total_waits > 0
)
where rank_no <= 10
order by rank_no;

select 'ACTIVE_SESSION|' ||
       nvl(username, 'BACKGROUND') || '|' ||
       nvl(module, 'N/A') || '|' ||
       nvl(event, 'ON CPU') || '|' ||
       nvl(wait_class, 'CPU') || '|' ||
       count(*)
from v$session
where status = 'ACTIVE'
group by nvl(username, 'BACKGROUND'), nvl(module, 'N/A'), nvl(event, 'ON CPU'), nvl(wait_class, 'CPU')
order by count(*) desc;

select 'SQL_CHILD_CURSOR|' ||
       sql_id || '|' ||
       count(*) || '|' ||
       sum(executions) || '|' ||
       to_char(round(sum(buffer_gets)/greatest(sum(executions),1), 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(round(sum(elapsed_time)/1000000/greatest(sum(executions),1), 4), 'FM999999990D0000', 'NLS_NUMERIC_CHARACTERS=.,')
from v$sql
where sql_id is not null
group by sql_id
having count(*) > 5
order by count(*) desc
fetch first 15 rows only;

exit
