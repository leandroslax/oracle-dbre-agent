set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'TOP_TABLE|' ||
       rank_no || '|' ||
       owner || '|' ||
       table_name || '|' ||
       tablespace_name || '|' ||
       to_char(size_gb, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       to_char(pct_total, 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select row_number() over (order by size_gb desc) rank_no,
         owner,
         table_name,
         tablespace_name,
         size_gb,
         case when total_gb > 0 then round((size_gb / total_gb) * 100, 2) else 0 end pct_total
  from (
    select owner,
           segment_name table_name,
           max(tablespace_name) keep (dense_rank last order by bytes) tablespace_name,
           round(sum(bytes) / 1024 / 1024 / 1024, 2) size_gb,
           sum(sum(bytes)) over () / 1024 / 1024 / 1024 total_gb
    from dba_segments
    where segment_type like 'TABLE%'
      and owner not in ('SYS','SYSTEM','SYSMAN','OUTLN','DBSNMP','WMSYS','XDB','ORDDATA','ORDSYS','MDSYS','CTXSYS')
    group by owner, segment_name
  )
)
where rank_no <= 10
order by rank_no;

exit
