-- Adoption KPIs from usage_log

-- Requests by type, with approval outcome for quotations
select
  request_type,
  count(*)                                 as total_requests,
  count(*) filter (where approved = true)  as approved,
  count(*) filter (where approved = false) as rejected,
  min(created_at)::date                    as first_use,
  max(created_at)::date                    as last_use
from usage_log
group by request_type;

-- Daily usage
select created_at::date as day, request_type, count(*) as requests
from usage_log
group by 1, 2
order by 1, 2;

-- Approval rate of quotations
select
  round(100.0 * count(*) filter (where approved) / nullif(count(*), 0), 1) as approval_rate_pct
from usage_log
where request_type = 'quotation';
