# Profiles e seguranca

## Quando usar
Use quando profiles Oracle estiverem fora da politica recomendada.

## Evidencia esperada
- `PROFILE_RISK` em `profiles.out`.
- Parametros como `FAILED_LOGIN_ATTEMPTS`, `PASSWORD_LIFE_TIME`, `PASSWORD_LOCK_TIME`, `PASSWORD_REUSE_TIME`.

## Causa provavel
- Profiles antigos sem politica de senha.
- Usuarios de aplicacao usando `DEFAULT`.
- Excecoes criadas sem revisao periodica.

## Validacao
```sql
select profile, resource_name, limit
from dba_profiles
where resource_type = 'PASSWORD'
order by profile, resource_name;

select username, profile, account_status
from dba_users
where profile = '<PROFILE_NAME>'
order by username;
```

## Acao recomendada
Alterar profile somente apos confirmar usuarios afetados e compatibilidade da aplicacao. Evitar bloqueio indevido de usuarios tecnicos.

## Quando escalar
Escalar quando profile fraco estiver associado a usuarios privilegiados, integracoes criticas ou contas compartilhadas.
