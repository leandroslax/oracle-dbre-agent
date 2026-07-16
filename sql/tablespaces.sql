set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'TABLESPACE|' ||
       tablespace_name || '|' ||
       to_char(used_pct, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(free_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(total_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(max_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(growth_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(effective_free_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(effective_used_pct, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       autoextend_files || '|' ||
       total_files
from (
  select df.tablespace_name,
         round(((df.total_bytes-nvl(fs.free_bytes,0))/df.total_bytes)*100,2) used_pct,
         round(nvl(fs.free_bytes,0)/1024/1024/1024,2) free_gb,
         round(df.total_bytes/1024/1024/1024,2) total_gb,
         round(df.max_bytes/1024/1024/1024,2) max_gb,
         round((df.max_bytes-df.total_bytes)/1024/1024/1024,2) growth_gb,
         round((nvl(fs.free_bytes,0) + greatest(df.max_bytes-df.total_bytes,0))/1024/1024/1024,2) effective_free_gb,
         round(((df.total_bytes-nvl(fs.free_bytes,0))/df.max_bytes)*100,2) effective_used_pct,
         df.autoextend_files,
         df.total_files
  from (
    select tablespace_name,
           sum(bytes) total_bytes,
           sum(case when autoextensible = 'YES' and maxbytes > bytes then maxbytes else bytes end) max_bytes,
           sum(case when autoextensible = 'YES' then 1 else 0 end) autoextend_files,
           count(*) total_files
    from dba_data_files
    group by tablespace_name
  ) df
  left join (
    select tablespace_name, sum(bytes) free_bytes
    from dba_free_space
    group by tablespace_name
  ) fs on fs.tablespace_name = df.tablespace_name
)
order by effective_used_pct desc;

exit
