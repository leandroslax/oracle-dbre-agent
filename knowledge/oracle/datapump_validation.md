# Validacao de backup Data Pump

## Quando usar
Use quando o log Data Pump estiver ausente, antigo, sem mensagem de sucesso ou com erros `ORA`, `UDE`, `EXP` ou `IMP`.

## Evidencia esperada
- Ultimo log em `DATAPUMP_LOG_PATH`.
- Mensagem de conclusao com sucesso no final do log.
- Dump e log dentro da idade maxima configurada.

## Causa provavel
- Export nao executou.
- Export terminou com erro.
- Diretorio de log configurado incorretamente.
- Falta de espaco ou permissao no filesystem.

## Validacao
```bash
cd /backup/datapump/log
ls -ltr
tail -80 <ULTIMO_LOG>.log
grep -Ei 'successfully completed|ORA-|UDE-|EXP-|IMP-' <ULTIMO_LOG>.log
```

## Acao recomendada
Manter o log com conclusao de sucesso e sem erros relevantes. Quando houver erro, revisar o dump gerado, espaco em disco, privilegios do directory object e parametros do export.

## Quando escalar
Escalar quando o Data Pump for ponto adicional de recuperacao/logistica e nao houver export valido recente.
