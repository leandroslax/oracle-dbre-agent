# Capacidade de tablespaces

## Quando usar
Use quando tablespace ou filesystem se aproximar dos limites configurados.

## Evidencia esperada
- Uso atual.
- Uso efetivo considerando `AUTOEXTEND` e `MAXSIZE`.
- Livre atual e livre efetivo.
- Filesystem com espaco suficiente para crescimento.

## Causa provavel
- Crescimento natural do banco.
- Datafiles sem autoextend ou com maxsize baixo.
- Retencao alta de historico.
- Processo de carga ou expurgo pendente.

## Validacao
```sql
select tablespace_name, file_name, bytes/1024/1024/1024 gb,
       autoextensible, maxbytes/1024/1024/1024 max_gb
from dba_data_files
order by tablespace_name, file_name;
```

```bash
df -h
```

## Acao recomendada
Antes de adicionar datafile, confirmar se os datafiles atuais ainda podem crescer e se o filesystem suporta o crescimento. Quando necessario, adicionar datafile em janela aprovada.

## Quando escalar
Escalar quando uso efetivo estiver critico, filesystem estiver baixo ou houver risco de parar processo de negocio.
