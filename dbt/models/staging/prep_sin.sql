{{ config(tags=["sin"]) }}

select
    cast(claim_id as varchar(16)) as ID_SIN,
    cast(contract_id as varchar(16)) as ID_POL,
    cast(act_type as varchar(32)) as CD_TYPE_ACTE,
    cast(claim_date as date) as DT_SIN,
    cast(billed_amount as number(12, 2)) as MT_FACT,
    cast(reimbursed_amount as number(12, 2)) as MT_REMB,
    case when billed_amount < 0 or reimbursed_amount > billed_amount then 'O' else 'N' end as FG_MT_INCOH,
    cast(_file as varchar(512)) as LB_FICHIER,
    cast(_loaded_at as timestamp) as DT_INTEG
from {{ source('raw', 'claims') }}
where claim_id is not null
  and contract_id is not null
