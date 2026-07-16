set pages 0 feedback off heading off verify off echo off trimspool on lines 32767

select 'PROFILE_RISK|' ||
       profile || '|' ||
       resource_name || '|' ||
       limit
from dba_profiles
where resource_name in (
  'FAILED_LOGIN_ATTEMPTS',
  'PASSWORD_LIFE_TIME',
  'PASSWORD_REUSE_TIME',
  'PASSWORD_REUSE_MAX',
  'PASSWORD_LOCK_TIME',
  'PASSWORD_GRACE_TIME'
)
and (
  upper(limit) = 'UNLIMITED'
  or (resource_name = 'FAILED_LOGIN_ATTEMPTS' and regexp_like(limit, '^[0-9]+$') and to_number(limit) > 10)
)
order by profile, resource_name;

select 'USER_RISK|' ||
       username || '|' ||
       account_status || '|' ||
       profile || '|' ||
       nvl(to_char(expiry_date, 'YYYY-MM-DD'), 'N/A')
from dba_users
where oracle_maintained = 'N'
  and account_status like 'OPEN%';

exit
