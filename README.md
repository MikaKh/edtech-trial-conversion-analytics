# End-to-End Product & Growth Analytics: EdTech Trial-to-Paid Conversion & Behavioral Lead Scoring

An end-to-end product and growth analytics case study for an online language school offering live 1-on-1 tutoring, mini-groups, speaking clubs, and self-paced courses across **Turkish** and **English** tracks. 

The project diagnoses conversion bottlenecks across acquisition channels, introduces a **24-hour post-trial behavioral lead scoring model**, evaluates **segment-level unit economics & gross margins**, identifies the critical **48-hour decision window**, and designs a statistically powered **A/B experiment** validated via Z-testing and Bootstrap resampling.

---

## 1. Executive Summary & Business Impact

* **Primary Funnel Bottleneck:** Paid social (`paid_social`) generates the highest lead volume (826 leads) and highest Average Order Value (**$108.59**), but suffers from a **54.8% trial show-up rate** compared to **71.5%** in `organic_social` and **76.7%** in `referral`.
* **Behavioral Inflection Point:** Users who complete a post-trial exercise and revisit the learning platform within 24 hours (`High Intent`) convert at **53.5%** ($110.23 AOV), with **58.3%** purchasing high-ticket 1-on-1 tutoring packages. Conversely, **52.5%** of trial attendees take zero post-trial actions (`At Risk`), dropping to a **9.7%** conversion rate.
* **Critical Conversion Window:** **74.6%** of all paid conversions ($20,697 of $28,654 total revenue) occur within the first **48 hours** post-trial.
* **Experimentation & Unit Economics Outcome:** Triggering a 3-minute interactive micro-quiz + 48-hour speaking club bonus 2 hours post-trial for `At Risk` users yielded a **+5.87 percentage point lift** in conversion (10.13% $\rightarrow$ 16.00%, $p = 0.00037$) with zero degradation in 30-day lesson retention ($p = 0.2477$). Accounting for teacher payout margins and bonus fulfillment costs ($3.50/order), **Net Gross Profit per Lead increased by +$2.23** ($4.58 $\rightarrow$ $6.82; 95% Bootstrap CI: `[+$0.73, +$3.72]`, 99.84% probability of positive lift), projecting **+$11,763** in incremental annual revenue.

---

## 2. Dataset Architecture & Schema

The relational dataset (`N = 1,800` users, `4,987` product events, `295` paid transactions) mirrors a multi-tier EdTech pricing catalog ($12–$264 USD) and realistic user behavior across a 90-day cohort:

* `users.csv`: User acquisition metadata (`user_id`, `created_at`, `language`, `acquisition_channel`, `device_type`).
* `product_events.csv`: Granular behavioral telemetry (`trial_booked`, `trial_no_show`, `trial_attended`, `lesson_exercise_completed`, `platform_revisit_24h`, `pricing_page_viewed`).
* `subscriptions.csv`: Transactional records (`transaction_id`, `user_id`, `paid_at`, `plan_type`, `amount_usd`, `lessons_completed_30d`).

---

## 3. SQL Diagnostic Findings (PostgreSQL)

Full SQL queries are available in [`02_funnel_and_scoring_analysis.sql`](02_funnel_and_scoring_analysis.sql).

![Funnel Bottleneck and Behavioral Scoring Dashboard](funnel_and_scoring_dashboard.png)

### A. Acquisition Channel Performance
| Acquisition Channel | Total Leads | Trials Attended | Show-Up Rate | Paid Users | Trial-to-Paid CR | Total Revenue | AOV |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **organic_social** | 641 | 458 | 71.5% | 131 | 28.6% | $11,753.00 | $89.72 |
| **paid_social** | 826 | 453 | 54.8% | 97 | 21.4% | $10,533.00 | $108.59 |
| **referral** | 189 | 145 | 76.7% | 48 | 33.1% | $4,656.00 | $97.00 |
| **direct_web** | 144 | 88 | 61.1% | 19 | 21.6% | $1,712.00 | $90.11 |

### B. Post-Trial Behavioral Lead Scoring (First 24 Hours)
| Lead Segment | Users | Share of Trials | Viewed Pricing | Paid Users | Conversion Rate | Avg Check |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **1. High Intent** (Exercise + Revisit 24h) | 314 | 27.4% | 225 | 168 | **53.5%** | $110.23 |
| **2. Medium Intent** (Single Action) | 229 | 20.0% | 150 | 69 | **30.1%** | $77.74 |
| **3. At Risk** (No Post-Trial Activity) | 601 | 52.5% | 155 | 58 | **9.7%** | $82.26 |

### C. Product Mix & Unit Economics by Segment
| Lead Segment | Primary Product Choice | Order Share | Gross Revenue | Est. Gross Profit |
| :--- | :--- | :---: | :---: | :---: |
| **High Intent** | 1-on-1 Tutoring (~45% margin) | 58.3% | $13,930.00 | $6,268.50 |
| **At Risk** | 1-on-1 Tutoring (~45% margin) | 36.2% | $2,309.00 | $1,039.05 |
| **At Risk** | Mini-Group (~60% margin) | 34.5% | $1,632.00 | $979.20 |
| **At Risk** | Self-Paced (~85% margin) | 15.5% | $490.00 | $416.50 |

### D. Time-to-Convert Decision Window
| Post-Trial Window | Paid Users | Share of Total Sales | Avg Check | Revenue |
| :--- | :---: | :---: | :---: | :---: |
| **Within 24 hours** | 121 | **41.0%** | $91.08 | $11,021.00 |
| **24 to 48 hours** | 99 | **33.6%** | $97.74 | $9,676.00 |
| **48 to 72 hours** | 19 | 6.4% | $105.32 | $2,001.00 |
| **Over 72 hours** | 56 | 19.0% | $106.36 | $5,956.00 |

---

## 4. A/B Experiment Design, Statistical Validation & Unit Economics

Full power analysis, hypothesis testing, and Bootstrap profit simulations are documented in [`03_ab_test_and_statistical_analysis.ipynb`](03_ab_test_and_statistical_analysis.ipynb).

![A/B Test Conversion Lift and Bootstrap Net Profit Results](ab_test_bootstrap_results.png)

* **Hypothesis:** Sending an automated WhatsApp/Telegram message 2 hours post-trial with a 3-minute interactive micro-quiz and a time-bound (+1 free speaking club session within 48h) offer will reactivate `At Risk` leads and lift Trial-to-Paid conversion from **9.7%** to **14.5%**.
* **Sample Size & Experiment Duration Trade-off:** Power analysis ($\alpha = 0.05$, $\text{power} = 0.80$) requires `718` users per variant (`1,436` total). Restricting traffic solely to `At Risk` leads (~6.7 users/day) requires ~30 weeks; expanding eligibility to all non-converting trial attendees at the 2-hour mark reduces test runtime to ~11 weeks without sacrificing statistical power.
* **Primary Metric (One-Sided Z-Test):**
  * **Control ($n = 750$):** 10.13% conversion (76 paid)
  * **Treatment ($n = 750$):** 16.00% conversion (120 paid)
  * **Lift & Significance:** **+5.87 pp** (+57.9% relative lift), $Z = 3.3708$, **$p = 0.00037$** (Statistically Significant).
* **Guardrail Metric (Welch's t-test on 30-Day Lessons Completed):** Control mean `6.86` lessons vs. Treatment mean `6.49` lessons ($p = 0.2477$), confirming no post-purchase retention degradation.
* **Unit Economics & Cannibalization Check (10,000-Iteration Bootstrap):** Accounting for a slight product-mix shift toward group/club tiers and a $3.50 bonus fulfillment cost per order, **Net Gross Profit per Lead increased from $4.58 to $6.82** (**+$2.23/lead**, 95% CI: `[+$0.73, +$3.72]`, **99.84%** probability of positive net lift).

---

## 5. Strategic Recommendations

1. **Automate Post-Trial Re-Engagement (0–2h Window):** Deploy automated messenger triggers with an interactive platform micro-quiz 2 hours after trial completion to capture the critical 48-hour decision window.
2. **CRM Lead Routing & Margin-Aware Downsell Playbook:** Route `High Intent` leads to sales managers immediately for high-ticket 1-on-1 packages ($145–$264), while offering price-sensitive `At Risk` leads an automated downsell path into higher-margin Mini-Group (~60%) and Self-Paced (~85%) tiers.
3. **Paid Social Show-Up Optimization:** Introduce SMS/WhatsApp calendar reminders 24 hours and 1 hour prior to scheduled trials for `paid_social` traffic to close the 16.7 pp show-up gap against organic channels.

---

## Repository Structure

* [`01_data_generation.ipynb`](01_data_generation.ipynb) — Reproducible Python synthetic dataset generator (`seed=42`).
* [`02_funnel_and_scoring_analysis.sql`](02_funnel_and_scoring_analysis.sql) — PostgreSQL queries for channel funnel diagnostics, behavioral scoring, unit economics, and time-to-convert analysis.
* [`03_ab_test_and_statistical_analysis.ipynb`](03_ab_test_and_statistical_analysis.ipynb) — Power analysis, Z-test for proportions, Welch's t-test guardrail validation, Bootstrap profit modeling, and visualization scripts.
* `funnel_and_scoring_dashboard.png`, `ab_test_bootstrap_results.png` — Presentation-ready analytical charts.
* `users.csv`, `product_events.csv`, `subscriptions.csv` — Raw relational datasets.
