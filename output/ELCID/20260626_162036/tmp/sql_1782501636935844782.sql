set pages 0 feedback off heading off verify off echo off trimspool on lines 32767
select value from v$diag_info where name = 'Diag Trace';
exit
