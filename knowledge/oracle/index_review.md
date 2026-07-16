# Revisao de indices e SQL caro

## Quando usar
Use quando houver `TABLE ACCESS FULL` frequente, top SQL com alto custo, ou recomendacao agregada de `CREATE INDEX`.

## Evidencia esperada
- `SQL_ID`.
- Objeto e owner.
- Colunas inferidas por predicado.
- Indices existentes na tabela.
- Execucoes, buffers e disk reads.

## Causa provavel
- Predicado sem indice adequado.
- Estatisticas desatualizadas.
- Baixa seletividade da coluna.
- Plano aceitavel para tabela pequena ou consulta analitica.

## Validacao
```sql
select * from table(dbms_xplan.display_cursor('<SQL_ID>', null, 'ALLSTATS LAST +PEEKED_BINDS'));

select column_name, num_distinct, density, num_nulls, histogram
from dba_tab_col_statistics
where owner = '<OWNER>'
  and table_name = '<TABLE_NAME>';

select i.owner, i.index_name, i.uniqueness, i.status, i.visibility,
       listagg(ic.column_name, ', ') within group (order by ic.column_position) columns
from dba_indexes i
join dba_ind_columns ic
  on ic.index_owner = i.owner
 and ic.index_name = i.index_name
 and ic.table_owner = i.table_owner
 and ic.table_name = i.table_name
where i.table_owner = '<OWNER>'
  and i.table_name = '<TABLE_NAME>'
group by i.owner, i.index_name, i.uniqueness, i.status, i.visibility;
```

## Acao recomendada
Criar indice somente apos validar seletividade, impacto em DML, estatisticas e indices existentes parecidos. Em producao, preferir janela aprovada e teste com plano antes/depois.

## Quando escalar
Escalar quando SQL caro impactar processo online, fechamento, expedicao, integracao ou janela de lote.
