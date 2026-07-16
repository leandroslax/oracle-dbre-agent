# Jobs e sessoes bloqueantes

## Quando usar
Use quando houver jobs com falha recente ou sessoes bloqueantes acima do tempo limite.

## Evidencia esperada
- Job com status de falha em `DBA_SCHEDULER_JOB_RUN_DETAILS`.
- Sessoes com bloqueio persistente.
- Horario correlacionado com processos de negocio.

## Causa provavel
- Procedure/package com erro.
- Objeto invalido.
- Concorrencia entre lote e operacao online.
- Transacao aberta por aplicacao.

## Validacao
```sql
select owner, job_name, status, error#, actual_start_date, run_duration, additional_info
from dba_scheduler_job_run_details
where actual_start_date > systimestamp - interval '2' day
order by actual_start_date desc;

select sid, serial#, username, blocking_session, event, seconds_in_wait
from v$session
where blocking_session is not null;
```

## Acao recomendada
Validar impacto antes de matar sessao. Para job, corrigir erro raiz e reexecutar em janela aprovada quando necessario.

## Quando escalar
Escalar quando bloqueio afetar faturamento, separacao, expedicao, integracao ou fechamento.
