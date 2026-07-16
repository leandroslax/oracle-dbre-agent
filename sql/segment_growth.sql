set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'SCHEMA_SIZE|' ||
       rank_no || '|' ||
       owner || '|' ||
       to_char(size_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(pct_total, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select row_number() over (order by size_gb desc) rank_no,
         owner,
         size_gb,
         case when total_gb > 0 then round((size_gb/total_gb)*100, 2) else 0 end pct_total
  from (
    select owner,
           round(sum(bytes)/1024/1024/1024, 2) size_gb,
           sum(sum(bytes)) over ()/1024/1024/1024 total_gb
    from dba_segments
    where owner not in ('SYS','SYSTEM','SYSMAN','OUTLN','DBSNMP','WMSYS','XDB','ORDDATA','ORDSYS','MDSYS','CTXSYS')
    group by owner
  )
)
where rank_no <= 15
order by rank_no;

select 'SEGMENT_SIZE|' ||
       rank_no || '|' ||
       owner || '|' ||
       segment_name || '|' ||
       segment_type || '|' ||
       tablespace_name || '|' ||
       to_char(size_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select row_number() over (order by bytes desc) rank_no,
         owner,
         segment_name,
         segment_type,
         tablespace_name,
         round(bytes/1024/1024/1024, 2) size_gb
  from dba_segments
  where owner not in ('SYS','SYSTEM','SYSMAN','OUTLN','DBSNMP','WMSYS','XDB','ORDDATA','ORDSYS','MDSYS','CTXSYS')
)
where rank_no <= 30
order by rank_no;

exit
