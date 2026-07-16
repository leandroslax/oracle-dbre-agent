# Politica de mudanca em producao

## Principios
- O agente nunca executa acao corretiva automaticamente.
- Toda mudanca exige aprovacao DBA.
- Toda recomendacao deve ter evidencia, validacao e plano de rollback quando aplicavel.
- Comandos de DDL devem ser avaliados por impacto em disponibilidade, locks, DML e janela operacional.

## Mudancas que exigem aprovacao explicita
- `ALTER TABLESPACE` e adicao de datafile.
- `CREATE INDEX`, `ALTER INDEX`, `DROP INDEX`.
- `ALTER PROFILE`.
- Recompilacao massiva de schema.
- Kill session.
- Ajustes em backup, archive, RMAN ou Data Pump.

## Validacao
- Confirmar backup valido.
- Confirmar filesystem e capacidade.
- Confirmar impacto em aplicacao.
- Registrar evidencias antes e depois.

## Pos-mudanca
- Reexecutar coleta DBRE.
- Comparar score e findings.
- Anexar evidencia no chamado ou historico operacional.
