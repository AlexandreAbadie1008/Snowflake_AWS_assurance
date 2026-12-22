-- Information Mart : sinistralité mensuelle, construite uniquement à partir du Raw Vault (hub / lnk / sat).
-- Stratégie annule et remplace : la table est entièrement remplacée à chaque exécution.
-- Pour chaque objet, on retient la dernière version du satellite.
with sin as (
    select h.PK_SIN, s.CD_TYPE_ACTE, s.DT_SIN, s.MT_FACT, s.MT_REMB, s.FG_MT_INCOH
    from {{ ref('hub_sin') }} h
    join {{ ref('sat_sin') }} s on h.PK_SIN = s.PK_SIN
    qualify row_number() over (partition by s.PK_SIN order by s.DT_INTEG desc) = 1
),
pol as (
    select h.PK_POL, s.CD_FORMULE
    from {{ ref('hub_pol') }} h
    join {{ ref('sat_pol') }} s on h.PK_POL = s.PK_POL
    qualify row_number() over (partition by s.PK_POL order by s.DT_INTEG desc) = 1
),
mbr as (
    select h.PK_MBR, s.CD_REGION
    from {{ ref('hub_mbr') }} h
    join {{ ref('sat_mbr') }} s on h.PK_MBR = s.PK_MBR
    qualify row_number() over (partition by s.PK_MBR order by s.DT_INTEG desc) = 1
)
select
    date_trunc('month', sin.DT_SIN)::date as DT_MOIS_SIN,
    mbr.CD_REGION as CD_REGION,
    pol.CD_FORMULE as CD_FORMULE,
    sin.CD_TYPE_ACTE as CD_TYPE_ACTE,
    count(*) as NB_SIN,
    sum(sin.MT_FACT) as MT_FACT,
    sum(sin.MT_REMB) as MT_REMB,
    round(sum(sin.MT_REMB) / nullif(sum(sin.MT_FACT), 0), 4) as TX_REMB
from sin
join {{ ref('lnk_pol_sin') }} l_cs on sin.PK_SIN = l_cs.PK_SIN
join pol on l_cs.PK_POL = pol.PK_POL
join {{ ref('lnk_mbr_pol') }} l_ac on pol.PK_POL = l_ac.PK_POL
join mbr on l_ac.PK_MBR = mbr.PK_MBR
where sin.FG_MT_INCOH = 'N'
group by all
