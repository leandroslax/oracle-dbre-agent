set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'DATAFILE|' ||
       tablespace_name || '|' ||
       file_id || '|' ||
       file_name || '|' ||
       to_char(round(bytes/1024/1024/1024,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,') || '|' ||
       autoextensible || '|' ||
       to_char(round(maxbytes/1024/1024/1024,2), 'FM999999990D00', 'NLS_NUMERIC_CHARACTERS=.,')
from dba_data_files
order by tablespace_name, file_id;

exit
