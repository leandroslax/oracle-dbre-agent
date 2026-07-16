# Validacao de backup RMAN

## Quando usar
Use quando o ultimo backup `COMPLETED` estiver fora da janela esperada ou quando houver status ruim recente no RMAN.

## Evidencia esperada
- `RMAN_LAST_SUCCESS` recente.
- `RMAN_RECENT_BAD_STATUS_COUNT` igual a zero.
- Arquivos recentes no caminho configurado em `RMAN_PATH`.

## Causa provavel
- Job de backup nao executou.
- Backup terminou com `FAILED`, `COMPLETED WITH ERRORS` ou `COMPLETED WITH WARNINGS`.
- Caminho de backup incorreto no `.env`.
- Problema de espaco, permissao, canal ou archive log.

## Validacao
```bash
rman target /
```

```sql
LIST BACKUP SUMMARY;
LIST BACKUP OF DATABASE COMPLETED AFTER 'SYSDATE-7';
LIST ARCHIVELOG ALL COMPLETED AFTER 'SYSDATE-2';
RESTORE DATABASE VALIDATE;
```

## Acao recomendada
Validar se existe backup recuperavel dentro da janela definida. Se houver falha, revisar log RMAN, espaco em disco, permissao do diretorio e status dos archive logs.

## Quando escalar
Escalar imediatamente quando nao houver backup valido recente em ambiente de producao.
