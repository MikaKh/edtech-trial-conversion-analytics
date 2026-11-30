-- Funnel conversion & revenue breakdown by acquisition channel
WITH user_funnel AS (
    SELECT 
        u.user_id,
        u.acquisition_channel,
        MAX(CASE WHEN e.event_name = 'trial_booked' THEN 1 ELSE 0 END) AS is_booked,
        MAX(CASE WHEN e.event_name = 'trial_attended' THEN 1 ELSE 0 END) AS is_attended,
        MAX(CASE WHEN e.event_name = 'lesson_exercise_completed' THEN 1 ELSE 0 END) AS did_exercise,
        MAX(CASE WHEN e.event_name = 'platform_revisit_24h' THEN 1 ELSE 0 END) AS did_revisit,
        CASE WHEN s.transaction_id IS NOT NULL THEN 1 ELSE 0 END AS is_paid,
        COALESCE(s.amount_usd, 0) AS revenue_usd
    FROM users u
    LEFT JOIN product_events e ON u.user_id = e.user_id
    LEFT JOIN subscriptions s ON u.user_id = s.user_id
    GROUP BY u.user_id, u.acquisition_channel, s.transaction_id, s.amount_usd
)
SELECT 
    acquisition_channel,
    COUNT(*) AS leads_total,
    SUM(is_attended) AS trials_attended,
    ROUND(100.0 * SUM(is_attended) / COUNT(*), 1) AS show_up_rate_pct,
    SUM(did_exercise) AS completed_exercise,
    SUM(is_paid) AS paid_users,
    ROUND(100.0 * SUM(is_paid) / NULLIF(SUM(is_attended), 0), 1) AS trial_to_paid_pct,
    SUM(revenue_usd) AS total_revenue_usd,
    ROUND(SUM(revenue_usd) / NULLIF(SUM(is_paid), 0), 2) AS aov_usd
FROM user_funnel
GROUP BY acquisition_channel
ORDER BY total_revenue_usd DESC;

-- Query 2: Behavioral Lead Scoring (Post-Trial 24h Engagement vs Conversion)
WITH post_trial_behavior AS (
    SELECT 
        u.user_id,
        u.language,
        MAX(CASE WHEN e.event_name = 'trial_attended' THEN 1 ELSE 0 END) AS is_attended,
        MAX(CASE WHEN e.event_name = 'lesson_exercise_completed' THEN 1 ELSE 0 END) AS did_exercise,
        MAX(CASE WHEN e.event_name = 'platform_revisit_24h' THEN 1 ELSE 0 END) AS did_revisit,
        MAX(CASE WHEN e.event_name = 'pricing_page_viewed' THEN 1 ELSE 0 END) AS viewed_pricing,
        CASE WHEN s.transaction_id IS NOT NULL THEN 1 ELSE 0 END AS is_paid,
        COALESCE(s.amount_usd, 0) AS revenue_usd
    FROM users u
    LEFT JOIN product_events e ON u.user_id = e.user_id
    LEFT JOIN subscriptions s ON u.user_id = s.user_id
    GROUP BY u.user_id, u.language, s.transaction_id, s.amount_usd
),
scored_users AS (
    SELECT 
        *,
        CASE 
            WHEN did_exercise = 1 AND did_revisit = 1 THEN '1. High Intent (Exercise + Revisit 24h)'
            WHEN did_exercise = 1 OR did_revisit = 1 THEN '2. Medium Intent (Single Action)'
            ELSE '3. At Risk (No Post-Trial Activity)'
        END AS lead_segment
    FROM post_trial_behavior
    WHERE is_attended = 1
)
SELECT 
    lead_segment,
    COUNT(*) AS users_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 1) AS segment_share_pct,
    SUM(viewed_pricing) AS viewed_pricing_users,
    SUM(is_paid) AS paid_users,
    ROUND(100.0 * SUM(is_paid) / COUNT(*), 1) AS conversion_rate_pct,
    ROUND(AVG(NULLIF(revenue_usd, 0)), 2) AS avg_check_usd
FROM scored_users
GROUP BY lead_segment
ORDER BY lead_segment;


-- Query 3: Time-to-Convert Window & Language Performance
WITH conversion_timing AS (
    SELECT 
        u.user_id,
        u.language,
        e.event_timestamp AS trial_time,
        s.paid_at,
        s.amount_usd,
        EXTRACT(EPOCH FROM (s.paid_at - e.event_timestamp)) / 3600.0 AS hours_to_pay
    FROM users u
    JOIN product_events e 
        ON u.user_id = e.user_id AND e.event_name = 'trial_attended'
    JOIN subscriptions s 
        ON u.user_id = s.user_id
)
SELECT 
    CASE 
        WHEN hours_to_pay <= 24 THEN '1. Within 24 hours'
        WHEN hours_to_pay <= 48 THEN '2. 24 to 48 hours'
        WHEN hours_to_pay <= 72 THEN '3. 48 to 72 hours'
        ELSE '4. Over 72 hours'
    END AS conversion_window,
    COUNT(*) AS paid_users,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 1) AS share_of_total_sales_pct,
    ROUND(AVG(amount_usd), 2) AS avg_check_usd,
    SUM(amount_usd) AS revenue_usd
FROM conversion_timing
GROUP BY conversion_window
ORDER BY conversion_window;

-- Query 4: Product Mix & Unit Economics by Behavioral Segment
WITH user_segments AS (
    SELECT 
        u.user_id,
        u.language,
        CASE 
            WHEN MAX(CASE WHEN e.event_name = 'lesson_exercise_completed' THEN 1 ELSE 0 END) = 1 
             AND MAX(CASE WHEN e.event_name = 'platform_revisit_24h' THEN 1 ELSE 0 END) = 1 
            THEN 'High Intent'
            WHEN MAX(CASE WHEN e.event_name = 'lesson_exercise_completed' THEN 1 ELSE 0 END) = 1 
              OR MAX(CASE WHEN e.event_name = 'platform_revisit_24h' THEN 1 ELSE 0 END) = 1 
            THEN 'Medium Intent'
            ELSE 'At Risk'
        END AS lead_segment
    FROM users u
    JOIN product_events e ON u.user_id = e.user_id
    GROUP BY u.user_id, u.language
    HAVING MAX(CASE WHEN e.event_name = 'trial_attended' THEN 1 ELSE 0 END) = 1
),
categorized_sales AS (
    SELECT 
        us.lead_segment,
        s.plan_type,
        s.amount_usd,
        CASE 
            WHEN s.plan_type LIKE '%self%' THEN 'Self-Paced (High Margin ~85%)'
            WHEN s.plan_type LIKE '%club%' THEN 'Speaking Club (~65%)'
            WHEN s.plan_type LIKE '%group%' THEN 'Mini-Group (~60%)'
            ELSE '1-on-1 Tutoring (~45%)'
        END AS product_category,
        -- Estimated gross margin per transaction based on teacher payout structure
        CASE 
            WHEN s.plan_type LIKE '%self%' THEN s.amount_usd * 0.85
            WHEN s.plan_type LIKE '%club%' THEN s.amount_usd * 0.65
            WHEN s.plan_type LIKE '%group%' THEN s.amount_usd * 0.60
            ELSE s.amount_usd * 0.45
        END AS est_gross_profit_usd
    FROM user_segments us
    JOIN subscriptions s ON us.user_id = s.user_id
)
SELECT 
    lead_segment,
    product_category,
    COUNT(*) AS orders_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(PARTITION BY lead_segment), 1) AS share_within_segment_pct,
    SUM(amount_usd) AS gross_revenue_usd,
    ROUND(SUM(est_gross_profit_usd), 2) AS est_gross_profit_usd
FROM categorized_sales
GROUP BY lead_segment, product_category
ORDER BY lead_segment, gross_revenue_usd DESC;