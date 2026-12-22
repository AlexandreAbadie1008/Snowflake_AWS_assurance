-- Information Mart : une ligne par couple membre / police, construite uniquement à partir du Raw Vault.
-- Stratégie annule et remplace : la table est entièrement remplacée à chaque exécution.
with mbr as (
    select h.PK_MBR, h.ID_MBR, s.CD_REGION
    from {{ ref('hub_mbr') }} h
    join {{ ref('sat_mbr') }} s on h.PK_MBR = s.PK_MBR
    qualify row_number() over (partition by s.PK_MBR order by s.DT_INTEG desc) = 1
),
pol as (
    select h.PK_POL, h.ID_POL, s.CD_FORMULE, s.MT_PRIME_MENS
    from {{ ref('hub_pol') }} h
    join {{ ref('sat_pol') }} s on h.PK_POL = s.PK_POL
    qualify row_number() over (partition by s.PK_POL order by s.DT_INTEG desc) = 1
),
sin_cur as (
    select s.PK_SIN, s.MT_REMB, s.FG_MT_INCOH
    from {{ ref('sat_sin') }} s
    qualify row_number() over (partition by s.PK_SIN order by s.DT_INTEG desc) = 1
),
sin as (
    select l.PK_POL, count(*) as NB_SIN, sum(c.MT_REMB) as MT_REMB
    from {{ ref('lnk_pol_sin') }} l
    join sin_cur c on l.PK_SIN = c.PK_SIN
    where c.FG_MT_INCOH = 'N'
    group by l.PK_POL
)
select
    l.PK_MBR_POL as PK_MBR_POL,
    mbr.ID_MBR as ID_MBR,
    pol.ID_POL as ID_POL,
    mbr.CD_REGION as CD_REGION,
    pol.CD_FORMULE as CD_FORMULE,
    pol.MT_PRIME_MENS as MT_PRIME_MENS,
    coalesce(sin.NB_SIN, 0) as NB_SIN,
    coalesce(sin.MT_REMB, 0) as MT_REMB
from {{ ref('lnk_mbr_pol') }} l
join mbr on l.PK_MBR = mbr.PK_MBR
join pol on l.PK_POL = pol.PK_POL
left join sin on l.PK_POL = sin.PK_POL
