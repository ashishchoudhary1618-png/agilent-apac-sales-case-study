/* =====================================================================
   AGILENT APAC – MASTER VIEW: v_sales_master  (the only view needed)
   ONE ROW PER LEAD, with its opportunity and sale on the same row:
       lead  →  opportunity (deal)  →  sale (order)
   - Leads that never became a deal: opportunity and sale columns are empty.
   - Lost / open deals: sale columns are empty.
   - A 2-product deal is one row: what was bought + what was lost and why.
   - Postal codes with NO customers get one extra row each (only location
     and number_of_labs filled), so the white-space map shows them.
   - outcome + recommended_action on every row = the action list.
   No aggregation: all calculations are done in Tableau.
   Safe to re-run.
   ===================================================================== */


DROP VIEW IF EXISTS v_sales_master;

CREATE OR REPLACE VIEW public.v_sales_master
AS WITH deal AS (
         SELECT o.opportunity_id,
            min(o.created_date) AS opp_created_date,
            max(o.close_date) AS opp_close_date,
            min(o.opportunity_stage) AS opportunity_stage,
            count(*) AS products_quoted,
            sum(
                CASE
                    WHEN o.line_status = 'Lost'::text THEN 1
                    ELSE 0
                END) AS products_lost,
            string_agg(
                CASE
                    WHEN o.line_status = 'Lost'::text THEN p.product_name
                    ELSE NULL::text
                END, ', '::text ORDER BY o.line_no) AS lost_products,
            max(o.lost_reason) AS lost_reason,
            sum(o.quoted_value_usd) AS deal_value_usd,
            sum(
                CASE
                    WHEN o.line_status = 'Lost'::text THEN o.quoted_value_usd
                    ELSE 0::double precision
                END) AS lost_value_usd,
            sum(
                CASE
                    WHEN o.line_status = 'Lost'::text THEN o.quoted_value_usd - o.quantity::double precision * p.unit_cost_usd
                    ELSE 0::double precision
                END) AS lost_margin_usd,
                CASE
                    WHEN bool_or(o.line_status = 'Won'::text) AND bool_or(o.line_status = 'Lost'::text) THEN 1
                    ELSE 0
                END AS is_partial_win,
            max(o.order_id) AS order_id,
            min(
                CASE
                    WHEN o.line_no = 1 THEN p.product_name
                    ELSE NULL::text
                END) AS deal_main_product,
            min(
                CASE
                    WHEN o.line_no = 1 THEN p.product_line
                    ELSE NULL::text
                END) AS deal_main_product_line
           FROM opportunities o
             JOIN products p ON p.product_id = o.product_id
          GROUP BY o.opportunity_id
        ), cust AS (
         SELECT c.customer_id,
            c.territory_id,
            c.customer_name,
            c.industry,
            c.postal_code,
            c.city,
            c.country,
            t.territory_name,
            c.latitude,
            c.longitude,
            r.rep_name AS account_owner,
            r.annual_quota_usd AS owner_quota_usd,
            c.usual_sales_channel,
            c.potential_annual_spend_usd,
            m.number_of_labs
           FROM customers c
             JOIN territories t ON t.territory_id = c.territory_id
             JOIN sales_reps r ON r.rep_id = c.account_owner_rep_id
             LEFT JOIN market_by_postcode m ON m.postal_code = c.postal_code AND m.city = c.city
        )
 SELECT l.lead_id,
    l.lead_date,
    l.fiscal_year AS lead_fiscal_year,
    l.lead_source,
    l.lead_status,
    l.disqualified_reason AS lead_lost_reason,
    l.product_line_interest,
    c.customer_id,
    c.customer_name,
    c.industry,
    c.postal_code,
    c.city,
    c.country,
    c.territory_name,
    c.latitude,
    c.longitude,
    c.number_of_labs,
    c.account_owner,
    c.owner_quota_usd,
    c.usual_sales_channel,
    c.potential_annual_spend_usd,
    d.opportunity_id,
    d.opp_created_date,
    d.opp_close_date,
    d.opportunity_stage,
    d.deal_main_product,
    d.deal_main_product_line,
    d.products_quoted,
    d.products_lost,
    d.lost_products,
    d.lost_reason,
    d.is_partial_win,
    round(d.deal_value_usd::numeric, 2) AS deal_value_usd,
    round(d.lost_value_usd::numeric, 2) AS lost_value_usd,
    round(d.lost_margin_usd::numeric, 2) AS lost_margin_usd,
    s.order_id,
    s.order_date AS sale_date,
    s.fiscal_year AS sale_fiscal_year,
    s.sales_channel,
    p.product_name AS sold_product,
    p.product_line AS sold_product_line,
    s.quantity AS sold_quantity,
    s.revenue_usd,
    s.quantity::double precision * p.unit_cost_usd AS cost_usd,
    (s.quantity * p.unit_price_usd)::double precision - s.revenue_usd AS discount_usd,
        CASE
            WHEN l.lead_status = 'Disqualified'::text THEN 'Lost at lead stage'::text
            WHEN l.lead_status = 'Nurturing'::text THEN 'Open lead'::text
            WHEN d.opportunity_stage = 'Lost'::text THEN 'Lost at opportunity stage'::text
            WHEN d.opportunity_stage = 'Open'::text THEN 'Open opportunity'::text
            WHEN d.is_partial_win = 1 THEN 'Won (partially)'::text
            ELSE 'Won'::text
        END AS outcome,
        CASE
            WHEN l.lead_status = 'Disqualified'::text THEN
            CASE l.disqualified_reason
                WHEN 'No budget'::text THEN 'Re-contact in next budget cycle'::text
                WHEN 'Already using competitor'::text THEN 'Competitive displacement offer'::text
                WHEN 'No response'::text THEN 'Re-engage with a campaign'::text
                WHEN 'Not a fit for our products'::text THEN 'No action'::text
                ELSE 'Clean up CRM record'::text
            END
            WHEN l.lead_status = 'Nurturing'::text THEN 'Follow up the lead'::text
            WHEN d.opportunity_stage = 'Lost'::text THEN
            CASE d.lost_reason
                WHEN 'Price too high'::text THEN 'Review price / offer discount'::text
                WHEN 'Bought from competitor'::text THEN 'Win back at next renewal'::text
                WHEN 'No budget this year'::text THEN 'Re-quote next fiscal year'::text
                WHEN 'Timing - postponed'::text THEN 'Follow up on new timeline'::text
                ELSE 'Escalate to decision maker'::text
            END
            WHEN d.opportunity_stage = 'Open'::text THEN 'Push to close'::text
            WHEN d.is_partial_win = 1 THEN 'Re-pitch: '::text || d.lost_products
            ELSE 'Upsell / cross-sell'::text
        END AS recommended_action,
        CASE
            WHEN COALESCE(d.deal_main_product_line, l.product_line_interest) = 'Software'::text THEN 'Not needed'::text
            WHEN ps.territory_id IS NOT NULL THEN 'Yes'::text
            ELSE 'No'::text
        END AS specialist_available
   FROM leads l
     JOIN cust c ON c.customer_id = l.customer_id
     LEFT JOIN deal d ON d.opportunity_id = l.opportunity_id
     LEFT JOIN sales s ON s.order_id = d.order_id
     LEFT JOIN products p ON p.product_id = s.product_id
     LEFT JOIN ( SELECT DISTINCT product_specialists.territory_id,
            product_specialists.product_line
           FROM product_specialists) ps ON ps.territory_id = c.territory_id AND ps.product_line = COALESCE(d.deal_main_product_line, l.product_line_interest)
UNION ALL
 SELECT NULL::text AS lead_id,
    NULL::timestamp without time zone AS lead_date,
    NULL::integer AS lead_fiscal_year,
    NULL::text AS lead_source,
    NULL::text AS lead_status,
    NULL::text AS lead_lost_reason,
    NULL::text AS product_line_interest,
    NULL::text AS customer_id,
    NULL::text AS customer_name,
    NULL::text AS industry,
    m.postal_code,
    m.city,
    m.country,
    t.territory_name,
    m.latitude,
    m.longitude,
    m.number_of_labs,
    NULL::text AS account_owner,
    NULL::bigint AS owner_quota_usd,
    NULL::text AS usual_sales_channel,
    NULL::bigint AS potential_annual_spend_usd,
    NULL::text AS opportunity_id,
    NULL::timestamp without time zone AS opp_created_date,
    NULL::timestamp without time zone AS opp_close_date,
    NULL::text AS opportunity_stage,
    NULL::text AS deal_main_product,
    NULL::text AS deal_main_product_line,
    NULL::bigint AS products_quoted,
    NULL::bigint AS products_lost,
    NULL::text AS lost_products,
    NULL::text AS lost_reason,
    NULL::integer AS is_partial_win,
    NULL::numeric AS deal_value_usd,
    NULL::numeric AS lost_value_usd,
    NULL::numeric AS lost_margin_usd,
    NULL::text AS order_id,
    NULL::timestamp without time zone AS sale_date,
    NULL::integer AS sale_fiscal_year,
    NULL::text AS sales_channel,
    NULL::text AS sold_product,
    NULL::text AS sold_product_line,
    NULL::bigint AS sold_quantity,
    NULL::double precision AS revenue_usd,
    NULL::double precision AS cost_usd,
    NULL::double precision AS discount_usd,
    'White space (no customer)'::text AS outcome,
    'Prospect new labs in this postal code'::text AS recommended_action,
    NULL::text AS specialist_available
   FROM market_by_postcode m
     JOIN territories t ON t.territory_id = m.territory_id
  WHERE NOT (EXISTS ( SELECT 1
           FROM customers c
          WHERE c.postal_code = m.postal_code AND c.city = m.city));