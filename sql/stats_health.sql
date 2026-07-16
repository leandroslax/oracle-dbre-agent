set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'STALE_TABLE_STATS|' ||
       owner || '|' ||
       table_name || '|' ||
       nvl(to_char(last_analyzed, 'YYYY-MM-DD HH24:MI:SS'), 'NUNCA') || '|' ||
       nvl(stale_stats, 'NO') || '|' ||
       num_rows || '|' ||
       to_char(round(blocks*8/1024, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select owner,
         table_name,
         last_analyzed,
         stale_stats,
         nvl(num_rows,0) num_rows,
         nvl(blocks,0) blocks
  from dba_tab_statistics
  where owner not in ('SYS','SYSTEM','SYSMAN','OUTLN','DBSNMP','WMSYS','XDB','ORDDATA','ORDSYS','MDSYS','CTXSYS')
    and object_type = 'TABLE'
    and (last_analyzed is null or stale_stats = 'YES' or last_analyzed < sysdate - 30)
  order by
    case when last_analyzed is null then 0 else 1 end,
    nvl(blocks,0) desc,
    last_analyzed
)
where rownum <= 30;

select 'STALE_INDEX_STATS|' ||
       owner || '|' ||
       index_name || '|' ||
       table_name || '|' ||
       nvl(to_char(last_analyzed, 'YYYY-MM-DD HH24:MI:SS'), 'NUNCA') || '|' ||
       nvl(stale_stats, 'NO') || '|' ||
       to_char(round(leaf_blocks*8/1024, 2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from (
  select owner,
         index_name,
         table_name,
         last_analyzed,
         stale_stats,
         nvl(leaf_blocks,0) leaf_blocks
  from dba_ind_statistics
  where owner not in ('SYS','SYSTEM','SYSMAN','OUTLN','DBSNMP','WMSYS','XDB','ORDDATA','ORDSYS','MDSYS','CTXSYS')
    and (last_analyzed is null or stale_stats = 'YES' or last_analyzed < sysdate - 30)
  order by
    case when last_analyzed is null then 0 else 1 end,
    nvl(leaf_blocks,0) desc,
    last_analyzed
)
where rownum <= 30;

exit
