# Alert log com erros ORA do servidor

## Quando usar
Use quando o alert log apresentar erros ORA relevantes do servidor de banco.

## Evidencia esperada
- ORA-00600, ORA-07445, ORA-04030, ORA-04031.
- ORA-01652, ORA-01653, ORA-01654.
- ORA-19809, ORA-19815, ORA-19502.
- Erros de corrupcao, media recovery, datafile ou archive.

## Causa provavel
- Falha interna ou bug.
- Pressao de memoria/shared pool/PGA.
- Falta de espaco em tablespace, temp, archive ou FRA.
- Problema de storage ou arquivo de dados.

## Validacao
```bash
adrci exec="show homes; show alert -tail 200"
grep -Ei 'ORA-00600|ORA-07445|ORA-04030|ORA-04031|ORA-01652|ORA-01653|ORA-01654|ORA-19809|ORA-19815|ORA-19502|ORA-01157|ORA-01578' <ALERT_LOG_PATH> | tail -100
```

## Acao recomendada
Classificar o erro por impacto, correlacionar horario com jobs, backup, SQLs caros e eventos de OS. Tratar causa raiz antes de apenas limpar sintomas.

## Quando escalar
Escalar imediatamente para erros internos, corrupcao, datafile, archive/FRA cheio ou indisponibilidade.
