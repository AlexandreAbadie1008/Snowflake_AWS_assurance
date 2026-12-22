-- Échoue si plus de 5 % des sinistres chargés ont des montants incohérents (FG_MT_INCOH = 'O')
with comptes as (
    select
        count_if(FG_MT_INCOH = 'O') as NB_INCOH,
        count(*) as NB_TOTAL
    from {{ ref('prep_sin') }}
)
select NB_INCOH, NB_TOTAL
from comptes
where NB_TOTAL > 0
  and NB_INCOH / NB_TOTAL > 0.05
