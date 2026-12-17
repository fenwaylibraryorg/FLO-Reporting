--metadb:function userOverduesHolds

DROP FUNCTION IF EXISTS userOverduesHolds;

CREATE FUNCTION userOverduesHolds(
  user_active text DEFAULT '%'
)
RETURNS TABLE(
    hrid text,
    hold_count integer,
    title text,
    contributor_name text,
    call_no text,
    loan_due_date date,
    surname text,
    middle_name text,
    first_name text,
    user_email text,
    user_phone text,
    username text,
    user_exp_date date,
    user_active text,
    barcode text
  )
AS $$
with inst_contributors as (
select
	ic.instance_id,
	ic.contributor_name
from
	folio_derived.instance_contributors ic
where
	ic.contributor_is_primary = 'TRUE'
group by
	ic.instance_id,
	ic.contributor_name
  ),
  hold_count as (
  select count(rt.id) as hold_count, it2.id as instance_id
  from
  folio_inventory.instance__t it2
  left join folio_circulation.request__t rt on
    (rt.instance_id = it2.id)
  where rt.status like 'Open%'
  group by it2.id 
  ) 
select distinct
	it2.hrid,
    hc.hold_count,
	it2.title,
    ic2.contributor_name, 
    concat(hrt.call_number_prefix, hrt.call_number) as call_no,
    (lt.due_date at TIME zone 'America/New_York')::date as loan_due_date,
    jsonb_extract_path_text(u."jsonb", 'personal','lastName') as surname,
    jsonb_extract_path_text(u."jsonb", 'personal','middleName') as middle_name, 
    jsonb_extract_path_text(u."jsonb", 'personal','firstName') as first_name,
    jsonb_extract_path_text(u."jsonb", 'personal','email') as user_email,
    jsonb_extract_path_text(u."jsonb", 'personal','phone') as user_phone,
    ut.username,
    (ut.expiration_date at TIME zone 'America/New_York')::date as user_exp_date,
    jsonb_extract_path_text(u."jsonb", 'active') as user_active,
    ut.barcode
from
folio_circulation.loan__t lt
left join folio_circulation.loan lo on
	(lt.id = lo.id)
left join folio_inventory.item__t it on
	(lt.item_id = it.id)
left join folio_inventory.location__t loc on
    (it.effective_location_id = loc.id) 
left join folio_inventory.holdings_record__t hrt on
	(it.holdings_record_id = hrt.id)
left join folio_inventory.instance__t it2 on
	(it2.id = hrt.instance_id)
left join inst_contributors ic2 on
	(it2.id = ic2.instance_id)
left join folio_circulation.request__t rt on
    (rt.instance_id = it2.id) 
left join hold_count hc on 
    (hc.instance_id = it2.id) 
left join folio_users.users__t ut on
    (lt.user_id = ut.id) 
left join folio_users.users u on
    (ut.id = u.id) 
where
	rt.status like 'Open%'
	and (lt.due_date  at TIME zone 'America/New_York') < current_date
	and jsonb_extract_path_text(lo.jsonb,
	'status',
	'name') = 'Open' 
    and
    rt.request_type = 'Hold' 
    and 
    jsonb_extract_path_text(u."jsonb", 'active') ilike user_active 
order by (lt.due_date at TIME zone 'America/New_York')::date 
$$
LANGUAGE SQL
STABLE
PARALLEL SAFE;
