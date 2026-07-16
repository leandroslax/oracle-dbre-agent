set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'JOB_FAILED|' ||
       job_name || '|' ||
       status || '|' ||
       replace(nvl(additional_info, 'N/A'), '|', '/')
from dba_scheduler_job_run_details
where log_date > systimestamp - interval '1' day
  and status <> 'SUCCEEDED'
order by log_date desc;

exit
