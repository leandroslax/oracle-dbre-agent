# Objetos invalidos

## Quando usar
Use quando a coleta encontrar objetos invalidos em `DBA_OBJECTS` fora de `SYS` e `SYSTEM`.

## Evidencia esperada
- Linhas `INVALID_OBJECTS` e `INVALID_OBJECT_DETAIL` em `health.out`.
- Erros de compilacao disponiveis em `DBA_ERRORS`.

## Causa provavel
- Dependencia alterada ou removida.
- Package body com erro apos deploy.
- View ou trigger dependente de tabela/coluna alterada.
- Synonym apontando para objeto inexistente ou sem privilegio.

## Validacao
```sql
select owner, object_type, object_name, status
from dba_objects
where status <> 'VALID'
  and owner not in ('SYS','SYSTEM')
order by owner, object_type, object_name;

select owner, name, type, line, position, text
from dba_errors
where owner = '<OWNER>'
  and name = '<OBJECT_NAME>'
order by sequence;
```

## Acao recomendada
Recompilar primeiro o objeto especifico. Se continuar invalido, corrigir a dependencia apontada em `DBA_ERRORS`.

```sql
alter package <OWNER>.<PACKAGE_NAME> compile;
alter package <OWNER>.<PACKAGE_NAME> compile body;
alter view <OWNER>.<VIEW_NAME> compile;
alter trigger <OWNER>.<TRIGGER_NAME> compile;
exec dbms_utility.compile_schema(schema => '<OWNER>', compile_all => false);
```

## Quando escalar
Escalar quando o objeto invalido for usado por jobs criticos, integracoes, faturamento, separacao, expedicao ou processos online.
