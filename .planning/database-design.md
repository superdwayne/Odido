# Database Design Document: Odido Social Brand Sentiment Tool

## Table of Contents

1. [Entity-Relationship Diagram](#entity-relationship-diagram)
2. [Enum Types](#enum-types)
3. [Table Definitions](#table-definitions)
4. [Index Strategy](#index-strategy)
5. [Row Level Security Policies](#row-level-security-policies)
6. [JSON/JSONB Column Schemas](#jsonjsonb-column-schemas)
7. [Query Patterns Analysis](#query-patterns-analysis)
8. [Data Volume Estimates & Partitioning](#data-volume-estimates--partitioning)
9. [Seed Data Plan](#seed-data-plan)

---

## Entity-Relationship Diagram

```
 ┌──────────────┐
 │  auth.users   │
 │  (Supabase)   │
 └──────┬───────┘
        │ 1
        │
        │ 1
 ┌──────▼───────────────┐
 │    user_profiles      │
 │───────────────────────│
 │ id (PK)               │
 │ user_id (FK, UNIQUE)  │
 │ role                  │
 │ display_name          │
 │ avatar_url            │
 │ notification_prefs    │
 │ created_at            │
 │ updated_at            │
 └──────┬───────────────┘
        │
        │ acknowledged_by (FK)
        │
 ┌──────▼───────────────┐         ┌───────────────────────┐
 │   alert_instances     │────────►│     alert_rules       │
 │───────────────────────│  N:1    │───────────────────────│
 │ id (PK)               │         │ id (PK)               │
 │ alert_rule_id (FK)    │         │ name                  │
 │ triggered_at          │         │ metric                │
 │ metric_value          │         │ threshold             │
 │ resolved_at           │         │ comparison            │
 │ acknowledged_by (FK)  │         │ window_minutes        │
 │ metadata              │         │ enabled               │
 └───────────────────────┘         │ notify_email          │
                                   │ notify_webhook        │
                                   │ created_by (FK)       │
                                   │ created_at            │
                                   │ updated_at            │
                                   └───────────────────────┘

 ┌───────────────────────┐
 │     platforms          │
 │───────────────────────│
 │ id (PK)               │
 │ name                  │
 │ slug (UNIQUE)         │
 │ icon_url              │
 │ enabled               │
 │ config (JSONB)        │
 │ created_at            │
 │ updated_at            │
 └──────┬───────────────┘
        │ 1
        │
        │ N
 ┌──────▼───────────────┐       ┌───────────────────────┐
 │       posts           │──────►│     competitors       │
 │───────────────────────│  N:1  │───────────────────────│
 │ id (PK)               │       │ id (PK)               │
 │ platform_id (FK)      │       │ name                  │
 │ competitor_id (FK)    │       │ slug (UNIQUE)         │
 │ external_id           │       │ keywords              │
 │ author_handle         │       │ logo_url              │
 │ author_name           │       │ enabled               │
 │ content               │       │ created_at            │
 │ media_url             │       │ updated_at            │
 │ post_url              │       └───────────────────────┘
 │ posted_at             │
 │ ingested_at           │
 │ metadata (JSONB)      │
 └──┬──────────┬────────┘
    │          │
    │ 1        │ M
    │          │
    │ N        │
 ┌──▼──────┐  │  ┌───────────────────┐
 │sentiment │  │  │   post_topics     │
 │_scores   │  └─►│───────────────────│
 │──────────│     │ post_id (FK, PK)  │
 │ id (PK)  │     │ topic_id (FK, PK) │
 │ post_id  │     │ created_at        │
 │ sentiment│     └─────────┬─────────┘
 │ confidence│              │ N
 │ model_ver │              │
 │ analyzed  │              │ 1
 │ _at       │     ┌────────▼──────────┐
 └───────────┘     │     topics         │
                   │────────────────────│
                   │ id (PK)            │
                   │ name               │
                   │ slug (UNIQUE)      │
                   │ created_at         │
                   └────────────────────┘

 ┌───────────────────────┐       ┌───────────────────────┐
 │      reports           │◄──────│      insights         │
 │───────────────────────│  1:N  │───────────────────────│
 │ id (PK)               │       │ id (PK)               │
 │ title                 │       │ report_id (FK, NULL)  │
 │ type                  │       │ content               │
 │ content (JSONB)       │       │ category              │
 │ generated_at          │       │ severity              │
 │ period_start          │       │ generated_at          │
 │ period_end            │       │ metadata (JSONB)      │
 │ created_by (FK)       │       └───────────────────────┘
 └───────────────────────┘
```

### Relationship Summary

| Relationship | Type | Description |
|---|---|---|
| platforms -> posts | 1:N | Each post belongs to one platform |
| competitors -> posts | 1:N | A post may optionally belong to one competitor (NULL = Odido) |
| posts -> sentiment_scores | 1:N | A post may have multiple sentiment analyses (re-analysis with newer models) |
| posts <-> topics | M:N | Posts can have many topics; topics can appear on many posts (via post_topics) |
| alert_rules -> alert_instances | 1:N | Each rule can trigger many alert instances over time |
| reports -> insights | 1:N | Insights may optionally belong to a report |
| auth.users -> user_profiles | 1:1 | Each Supabase auth user has one profile |
| user_profiles -> alert_instances | 1:N | A user can acknowledge many alerts |
| user_profiles -> alert_rules | 1:N | A user can create many alert rules |
| user_profiles -> reports | 1:N | A user can create many reports |

---

## Enum Types

### `sentiment_type`
Classifies the emotional tone of a social media post.
```
'positive' | 'neutral' | 'negative'
```

### `report_type`
The cadence/type of generated report.
```
'daily' | 'weekly' | 'monthly' | 'custom'
```

### `insight_severity`
How urgent/important an insight is.
```
'info' | 'warning' | 'critical'
```

### `insight_category`
What kind of insight was generated.
```
'trend' | 'anomaly' | 'opportunity' | 'risk'
```

### `alert_metric`
Which metric an alert rule monitors.
```
'negative_percentage' | 'positive_percentage' | 'volume_spike' | 'sentiment_drop' | 'mention_count'
```

### `alert_comparison`
The comparison operator for alert threshold evaluation.
```
'gt' | 'lt' | 'eq' | 'gte' | 'lte'
```

### `user_role`
The functional role of a user within the tool.
```
'marketing' | 'customer_service' | 'executive' | 'admin'
```

### `alert_status`
Derived status for alert instances (not stored, computed from columns).
- **active**: `resolved_at IS NULL AND acknowledged_by IS NULL`
- **acknowledged**: `acknowledged_by IS NOT NULL AND resolved_at IS NULL`
- **resolved**: `resolved_at IS NOT NULL`

---

## Table Definitions

### 1. `platforms`
Stores the social media platforms that the tool can ingest data from.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `name` | `text` | NOT NULL | - | Display name (e.g., "Twitter/X") |
| `slug` | `text` | NOT NULL, UNIQUE | - | URL-safe identifier (e.g., "twitter") |
| `icon_url` | `text` | NULLABLE | `NULL` | URL to platform icon |
| `enabled` | `boolean` | NOT NULL | `true` | Whether ingestion is active |
| `config` | `jsonb` | NOT NULL | `'{}'::jsonb` | Platform-specific configuration (keywords, handles, hashtags) |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |
| `updated_at` | `timestamptz` | NOT NULL | `now()` | Last modification timestamp (UTC) |

### 2. `competitors`
Stores competitor brands that Odido wants to benchmark against.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `name` | `text` | NOT NULL | - | Competitor display name |
| `slug` | `text` | NOT NULL, UNIQUE | - | URL-safe identifier |
| `keywords` | `text[]` | NOT NULL | `'{}'::text[]` | Search terms for this competitor |
| `logo_url` | `text` | NULLABLE | `NULL` | URL to competitor logo |
| `enabled` | `boolean` | NOT NULL | `true` | Whether tracking is active |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |
| `updated_at` | `timestamptz` | NOT NULL | `now()` | Last modification timestamp (UTC) |

### 3. `posts`
Stores all ingested social media posts (Odido and competitor mentions).

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `platform_id` | `uuid` | NOT NULL, FK -> platforms(id) | - | Which platform this post came from |
| `competitor_id` | `uuid` | NULLABLE, FK -> competitors(id) | `NULL` | NULL = Odido mention; set = competitor mention |
| `external_id` | `text` | NOT NULL | - | Platform-native post ID |
| `author_handle` | `text` | NULLABLE | `NULL` | Author's username/handle |
| `author_name` | `text` | NULLABLE | `NULL` | Author's display name |
| `content` | `text` | NOT NULL | - | Post text content |
| `media_url` | `text` | NULLABLE | `NULL` | URL to attached media (image/video) |
| `post_url` | `text` | NULLABLE | `NULL` | Direct link to the original post |
| `posted_at` | `timestamptz` | NOT NULL | - | When the post was published (UTC) |
| `ingested_at` | `timestamptz` | NOT NULL | `now()` | When we ingested this post (UTC) |
| `metadata` | `jsonb` | NOT NULL | `'{}'::jsonb` | Platform-specific extra data |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |

**Unique Constraint:** `(platform_id, external_id)` -- prevents duplicate ingestion of the same post.

**Design Decision -- Odido vs Competitor:** When `competitor_id IS NULL`, the post is an Odido mention. When `competitor_id` references a competitor, the post is a competitor mention. This avoids creating a separate "brand" table and keeps the Odido brand implicit as "the default." Dashboard queries filter with `WHERE competitor_id IS NULL` for Odido data.

### 4. `sentiment_scores`
Stores AI-generated sentiment analysis results for posts.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `post_id` | `uuid` | NOT NULL, FK -> posts(id) ON DELETE CASCADE | - | The post that was analyzed |
| `sentiment` | `sentiment_type` | NOT NULL | - | Classified sentiment |
| `confidence` | `real` | NOT NULL, CHECK (0..1) | - | Model confidence score (0.0 to 1.0) |
| `model_version` | `text` | NOT NULL | - | Which AI model version produced this |
| `analyzed_at` | `timestamptz` | NOT NULL | `now()` | When analysis was performed (UTC) |

**Design Decision -- Multiple Scores per Post:** A post can have multiple sentiment_scores rows if re-analyzed with a newer model. The application should use `ORDER BY analyzed_at DESC LIMIT 1` to get the latest score, or use a view/materialized view for performance.

### 5. `topics`
Stores the universe of extracted topic tags.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `name` | `text` | NOT NULL | - | Display name of topic |
| `slug` | `text` | NOT NULL, UNIQUE | - | URL-safe identifier |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |

### 6. `post_topics`
Join table linking posts to their extracted topics.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `post_id` | `uuid` | NOT NULL, FK -> posts(id) ON DELETE CASCADE | - | The post |
| `topic_id` | `uuid` | NOT NULL, FK -> topics(id) ON DELETE CASCADE | - | The topic |
| `created_at` | `timestamptz` | NOT NULL | `now()` | When this association was created |

**Primary Key:** `(post_id, topic_id)` -- composite key prevents duplicate topic assignments.

### 7. `alert_rules`
Stores user-configured alert rules that define when notifications should fire.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `name` | `text` | NOT NULL | - | Human-readable rule name |
| `metric` | `alert_metric` | NOT NULL | - | Which metric to monitor |
| `threshold` | `real` | NOT NULL | - | Threshold value to compare against |
| `comparison` | `alert_comparison` | NOT NULL | - | Comparison operator |
| `window_minutes` | `integer` | NOT NULL, CHECK (> 0) | - | Time window for metric evaluation |
| `enabled` | `boolean` | NOT NULL | `true` | Whether rule is active |
| `notify_email` | `text` | NULLABLE | `NULL` | Email address for notifications |
| `notify_webhook` | `text` | NULLABLE | `NULL` | Webhook URL for notifications |
| `created_by` | `uuid` | NULLABLE, FK -> user_profiles(id) | `NULL` | Who created this rule |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |
| `updated_at` | `timestamptz` | NOT NULL | `now()` | Last modification timestamp (UTC) |

### 8. `alert_instances`
Stores actual alert triggers -- each row represents one time a rule fired.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `alert_rule_id` | `uuid` | NOT NULL, FK -> alert_rules(id) ON DELETE CASCADE | - | Which rule triggered |
| `triggered_at` | `timestamptz` | NOT NULL | `now()` | When the alert fired (UTC) |
| `metric_value` | `real` | NOT NULL | - | The actual metric value that triggered |
| `resolved_at` | `timestamptz` | NULLABLE | `NULL` | When the alert was resolved (NULL = still active) |
| `acknowledged_by` | `uuid` | NULLABLE, FK -> user_profiles(id) | `NULL` | Who acknowledged this alert |
| `metadata` | `jsonb` | NOT NULL | `'{}'::jsonb` | Additional context about the trigger |

### 9. `reports`
Stores generated reports (daily, weekly, monthly summaries).

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `title` | `text` | NOT NULL | - | Report title |
| `type` | `report_type` | NOT NULL | - | Cadence/type of report |
| `content` | `jsonb` | NOT NULL | `'{}'::jsonb` | Full report content (structured JSON) |
| `generated_at` | `timestamptz` | NOT NULL | `now()` | When report was generated (UTC) |
| `period_start` | `timestamptz` | NOT NULL | - | Start of reporting period (UTC) |
| `period_end` | `timestamptz` | NOT NULL | - | End of reporting period (UTC) |
| `created_by` | `uuid` | NULLABLE, FK -> user_profiles(id) | `NULL` | Who requested this report (NULL = system-generated) |

**Constraint:** `CHECK (period_start < period_end)` -- ensures valid date range.

### 10. `insights`
Stores individual AI-generated insights, optionally linked to a report.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `report_id` | `uuid` | NULLABLE, FK -> reports(id) ON DELETE SET NULL | `NULL` | Associated report (NULL = standalone insight) |
| `content` | `text` | NOT NULL | - | The insight text |
| `category` | `insight_category` | NOT NULL | - | What type of insight |
| `severity` | `insight_severity` | NOT NULL | `'info'` | How urgent/important |
| `generated_at` | `timestamptz` | NOT NULL | `now()` | When insight was generated (UTC) |
| `metadata` | `jsonb` | NOT NULL | `'{}'::jsonb` | Additional context data |

### 11. `user_profiles`
Extends Supabase auth.users with application-specific profile data.

| Column | Type | Constraints | Default | Description |
|---|---|---|---|---|
| `id` | `uuid` | PK | `gen_random_uuid()` | Unique identifier |
| `user_id` | `uuid` | NOT NULL, UNIQUE, FK -> auth.users(id) ON DELETE CASCADE | - | Reference to Supabase auth user |
| `role` | `user_role` | NOT NULL | `'marketing'` | User's functional role |
| `display_name` | `text` | NULLABLE | `NULL` | Preferred display name |
| `avatar_url` | `text` | NULLABLE | `NULL` | Profile picture URL |
| `notification_preferences` | `jsonb` | NOT NULL | See JSONB schemas | Notification settings |
| `created_at` | `timestamptz` | NOT NULL | `now()` | Row creation timestamp (UTC) |
| `updated_at` | `timestamptz` | NOT NULL | `now()` | Last modification timestamp (UTC) |

---

## Index Strategy

### Primary Key Indexes (Automatic)
Every table has a PK index on `id` (or composite PK for `post_topics`). These are created automatically by PostgreSQL.

### Unique Indexes (Automatic from constraints)
- `platforms.slug` -- UNIQUE
- `competitors.slug` -- UNIQUE
- `topics.slug` -- UNIQUE
- `posts(platform_id, external_id)` -- UNIQUE (dedup)
- `user_profiles.user_id` -- UNIQUE

### Additional Indexes

| Index | Table | Column(s) | Type | Justification |
|---|---|---|---|---|
| `idx_posts_platform_id` | posts | platform_id | btree | Filter posts by platform for platform-specific dashboards |
| `idx_posts_competitor_id` | posts | competitor_id | btree | Distinguish Odido vs competitor posts; heavily used in WHERE clauses |
| `idx_posts_posted_at` | posts | posted_at DESC | btree | Time-range queries are the most common filter on the dashboard |
| `idx_posts_ingested_at` | posts | ingested_at DESC | btree | Finding recently ingested posts for the analysis pipeline |
| `idx_posts_competitor_posted` | posts | competitor_id, posted_at DESC | btree composite | Optimizes the most common dashboard query: Odido posts in date range |
| `idx_sentiment_post_id` | sentiment_scores | post_id | btree | JOIN from posts to sentiment; used on every dashboard query |
| `idx_sentiment_sentiment` | sentiment_scores | sentiment | btree | Filter by sentiment type for pie charts, feeds |
| `idx_sentiment_analyzed_at` | sentiment_scores | analyzed_at DESC | btree | Find unprocessed posts, latest analyses |
| `idx_sentiment_post_analyzed` | sentiment_scores | post_id, analyzed_at DESC | btree composite | Get latest sentiment score per post efficiently |
| `idx_post_topics_topic_id` | post_topics | topic_id | btree | Reverse lookup: find all posts for a topic |
| `idx_alert_instances_rule_id` | alert_instances | alert_rule_id | btree | List all instances for a given rule |
| `idx_alert_instances_triggered` | alert_instances | triggered_at DESC | btree | Show recent alerts on the alerts page |
| `idx_alert_instances_unresolved` | alert_instances | resolved_at | btree (partial: WHERE resolved_at IS NULL) | Fast lookup of active/unresolved alerts |
| `idx_reports_type` | reports | type | btree | Filter reports by cadence |
| `idx_reports_generated_at` | reports | generated_at DESC | btree | Show latest reports first |
| `idx_insights_severity` | insights | severity | btree | Filter critical/warning insights for dashboard |
| `idx_insights_generated_at` | insights | generated_at DESC | btree | Show latest insights first |
| `idx_insights_report_id` | insights | report_id | btree | Fetch all insights for a report |

---

## Row Level Security Policies

All tables have RLS enabled. The tool uses service-role keys for backend operations (ingestion, analysis cron jobs) which bypass RLS. The policies below govern access through the Supabase client SDK (anon/authenticated keys).

### Helper Functions

```sql
-- Get the current user's profile ID
auth.uid() -- built-in Supabase function returning the user's UUID

-- Get the current user's role from user_profiles
get_user_role() -- custom function that queries user_profiles
```

### Policy Matrix

| Table | Policy Name | Operation | Role | Rule |
|---|---|---|---|---|
| **user_profiles** | `users_read_own_profile` | SELECT | authenticated | `user_id = auth.uid()` |
| **user_profiles** | `admins_read_all_profiles` | SELECT | authenticated | `get_user_role() = 'admin'` |
| **user_profiles** | `users_update_own_profile` | UPDATE | authenticated | `user_id = auth.uid()` |
| **user_profiles** | `users_insert_own_profile` | INSERT | authenticated | `user_id = auth.uid()` |
| **platforms** | `authenticated_read_platforms` | SELECT | authenticated | `true` (all authenticated users) |
| **platforms** | `admins_manage_platforms` | ALL | authenticated | `get_user_role() = 'admin'` |
| **competitors** | `authenticated_read_competitors` | SELECT | authenticated | `true` (all authenticated users) |
| **competitors** | `admins_manage_competitors` | ALL | authenticated | `get_user_role() = 'admin'` |
| **posts** | `authenticated_read_posts` | SELECT | authenticated | `true` (all authenticated users) |
| **sentiment_scores** | `authenticated_read_sentiments` | SELECT | authenticated | `true` (all authenticated users) |
| **topics** | `authenticated_read_topics` | SELECT | authenticated | `true` (all authenticated users) |
| **post_topics** | `authenticated_read_post_topics` | SELECT | authenticated | `true` (all authenticated users) |
| **alert_rules** | `authenticated_read_alert_rules` | SELECT | authenticated | `true` (all authenticated users) |
| **alert_rules** | `admins_manage_alert_rules` | INSERT, UPDATE, DELETE | authenticated | `get_user_role() IN ('admin', 'executive')` |
| **alert_instances** | `authenticated_read_alert_instances` | SELECT | authenticated | `true` (all authenticated users) |
| **alert_instances** | `authenticated_acknowledge_alerts` | UPDATE | authenticated | `true` (for acknowledgment only) |
| **reports** | `authenticated_read_reports` | SELECT | authenticated | `true` (all authenticated users) |
| **insights** | `authenticated_read_insights` | SELECT | authenticated | `true` (all authenticated users) |

**Note on INSERT/UPDATE/DELETE for data tables (posts, sentiment_scores, topics, post_topics, reports, insights):** These are written by backend cron jobs and server actions using the Supabase service-role key, which bypasses RLS entirely. No client-side INSERT/UPDATE/DELETE policies are needed for these tables.

---

## JSON/JSONB Column Schemas

### `platforms.config`
```jsonc
{
  "search_keywords": ["odido", "odido.nl", "@odido"],  // terms to search for
  "brand_handles": ["@odido", "@OdidoNL"],              // official handles
  "hashtags": ["#odido", "#OdidoNL"],                   // hashtags to track
  "rate_limit": {
    "requests_per_window": 300,                          // platform API rate limit
    "window_seconds": 900                                // rate limit window
  },
  "last_cursor": "abc123xyz",                            // pagination cursor for incremental ingestion
  "extra": {}                                            // platform-specific overrides
}
```

### `posts.metadata`
```jsonc
{
  // Twitter/X specific
  "retweet_count": 42,
  "like_count": 150,
  "reply_count": 7,
  "quote_count": 3,
  "language": "nl",
  "is_retweet": false,
  "hashtags": ["#odido", "#telecom"],
  "mentions": ["@odido"],

  // Instagram specific
  "like_count": 200,
  "comment_count": 15,
  "media_type": "IMAGE",           // IMAGE | VIDEO | CAROUSEL_ALBUM

  // Reddit specific
  "subreddit": "thenetherlands",
  "score": 45,
  "num_comments": 12,
  "is_self_post": true,

  // TikTok specific
  "view_count": 10000,
  "like_count": 500,
  "share_count": 20,
  "comment_count": 30,

  // Common
  "raw_response": {}               // optional: store entire API response for debugging
}
```

### `reports.content`
```jsonc
{
  "executive_summary": "Odido sentiment improved 5% week-over-week...",
  "sentiment_breakdown": {
    "positive": { "count": 1200, "percentage": 45.2 },
    "neutral": { "count": 900, "percentage": 33.9 },
    "negative": { "count": 555, "percentage": 20.9 }
  },
  "top_topics": [
    { "topic": "network-coverage", "count": 320, "sentiment_avg": 0.65 },
    { "topic": "customer-service", "count": 210, "sentiment_avg": 0.42 }
  ],
  "top_posts": [
    {
      "post_id": "uuid-here",
      "content_preview": "Best network in NL...",
      "sentiment": "positive",
      "engagement": 150
    }
  ],
  "comparison_to_previous": {
    "sentiment_change": +5.2,
    "volume_change": -3.1,
    "top_mover_topic": "5g-rollout"
  },
  "competitor_comparison": {
    "KPN": { "positive": 40.1, "neutral": 35.0, "negative": 24.9 },
    "Vodafone": { "positive": 38.5, "neutral": 30.2, "negative": 31.3 }
  },
  "ai_insights": [
    "Positive sentiment spike correlates with 5G expansion announcement",
    "Customer service mentions trending down -- investigate queue times"
  ]
}
```

### `user_profiles.notification_preferences`
```jsonc
{
  "email_enabled": true,
  "email_frequency": "daily",         // "realtime" | "daily" | "weekly" | "never"
  "alert_severities": ["warning", "critical"],  // which severities to be notified about
  "digest_time": "09:00",             // preferred digest delivery time (UTC HH:MM)
  "channels": {
    "email": true,
    "in_app": true,
    "webhook": false
  }
}
```

### `alert_instances.metadata`
```jsonc
{
  "window_start": "2025-01-15T10:00:00Z",
  "window_end": "2025-01-15T11:00:00Z",
  "sample_posts": ["uuid-1", "uuid-2", "uuid-3"],  // example posts that contributed
  "context": "Negative sentiment reached 35% in the last 60 minutes, exceeding threshold of 25%"
}
```

### `insights.metadata`
```jsonc
{
  "data_points": 1500,                   // how many posts were analyzed
  "period_start": "2025-01-08T00:00:00Z",
  "period_end": "2025-01-15T00:00:00Z",
  "related_topics": ["network-coverage", "billing"],
  "confidence": 0.87
}
```

---

## Query Patterns Analysis

### 1. Dashboard Summary Cards (US-016)
**Query:** Count posts in last 24h, group by sentiment, find most active platform.
```sql
-- Most common query; runs on every dashboard load
SELECT
  s.sentiment,
  COUNT(*) as count,
  p_platform.slug as platform_slug
FROM posts p
JOIN LATERAL (
  SELECT sentiment FROM sentiment_scores
  WHERE post_id = p.id ORDER BY analyzed_at DESC LIMIT 1
) s ON true
JOIN platforms p_platform ON p.platform_id = p_platform.id
WHERE p.competitor_id IS NULL
  AND p.posted_at >= NOW() - INTERVAL '24 hours'
GROUP BY s.sentiment, p_platform.slug;
```
**Indexes used:** `idx_posts_competitor_posted`, `idx_sentiment_post_analyzed`

### 2. Sentiment Pie Chart (US-017)
**Query:** Sentiment distribution for configurable time range.
```sql
SELECT sentiment, COUNT(*) as count
FROM sentiment_scores ss
JOIN posts p ON ss.post_id = p.id
WHERE p.competitor_id IS NULL
  AND p.posted_at >= $1 AND p.posted_at < $2
  AND ss.analyzed_at = (
    SELECT MAX(analyzed_at) FROM sentiment_scores WHERE post_id = p.id
  )
GROUP BY sentiment;
```
**Indexes used:** `idx_posts_competitor_posted`, `idx_sentiment_post_analyzed`

### 3. Recent Posts Feed (US-018)
**Query:** Latest 50 posts with sentiment and platform info.
```sql
SELECT p.*, s.sentiment, s.confidence, pl.name as platform_name, pl.icon_url
FROM posts p
JOIN platforms pl ON p.platform_id = pl.id
LEFT JOIN LATERAL (
  SELECT sentiment, confidence FROM sentiment_scores
  WHERE post_id = p.id ORDER BY analyzed_at DESC LIMIT 1
) s ON true
WHERE p.competitor_id IS NULL
ORDER BY p.posted_at DESC
LIMIT 50;
```
**Indexes used:** `idx_posts_competitor_posted`, `idx_sentiment_post_analyzed`

### 4. Historical Trend (US-019)
**Query:** Sentiment counts grouped by day over a date range.
```sql
SELECT
  DATE_TRUNC('day', p.posted_at) as bucket,
  s.sentiment,
  COUNT(*) as count
FROM posts p
JOIN LATERAL (
  SELECT sentiment FROM sentiment_scores
  WHERE post_id = p.id ORDER BY analyzed_at DESC LIMIT 1
) s ON true
WHERE p.competitor_id IS NULL
  AND p.posted_at >= $1 AND p.posted_at < $2
GROUP BY bucket, s.sentiment
ORDER BY bucket;
```
**Indexes used:** `idx_posts_competitor_posted`, `idx_sentiment_post_analyzed`

### 5. Competitor Comparison (US-021)
**Query:** Sentiment breakdown per competitor for a date range.
```sql
SELECT
  COALESCE(c.name, 'Odido') as brand,
  s.sentiment,
  COUNT(*) as count
FROM posts p
LEFT JOIN competitors c ON p.competitor_id = c.id
JOIN LATERAL (
  SELECT sentiment FROM sentiment_scores
  WHERE post_id = p.id ORDER BY analyzed_at DESC LIMIT 1
) s ON true
WHERE p.posted_at >= $1 AND p.posted_at < $2
GROUP BY brand, s.sentiment;
```
**Indexes used:** `idx_posts_competitor_id`, `idx_posts_posted_at`, `idx_sentiment_post_analyzed`

### 6. Topic Breakdown (US-020)
**Query:** Top 10 topics by post count with sentiment.
```sql
SELECT t.name, t.slug, s.sentiment, COUNT(*) as count
FROM post_topics pt
JOIN topics t ON pt.topic_id = t.id
JOIN posts p ON pt.post_id = p.id
JOIN LATERAL (
  SELECT sentiment FROM sentiment_scores
  WHERE post_id = p.id ORDER BY analyzed_at DESC LIMIT 1
) s ON true
WHERE p.competitor_id IS NULL
  AND p.posted_at >= $1 AND p.posted_at < $2
GROUP BY t.name, t.slug, s.sentiment
ORDER BY count DESC;
```
**Indexes used:** `idx_post_topics_topic_id`, `idx_sentiment_post_analyzed`

### 7. Unprocessed Posts (Analysis Pipeline)
**Query:** Find posts that have not been sentiment-analyzed yet.
```sql
SELECT p.id, p.content
FROM posts p
WHERE NOT EXISTS (
  SELECT 1 FROM sentiment_scores ss WHERE ss.post_id = p.id
)
ORDER BY p.ingested_at ASC
LIMIT 100;
```
**Indexes used:** `idx_posts_ingested_at`, `idx_sentiment_post_id`

### 8. Active Alerts (US-026)
**Query:** Unresolved alert instances.
```sql
SELECT ai.*, ar.name as rule_name, ar.metric, ar.threshold
FROM alert_instances ai
JOIN alert_rules ar ON ai.alert_rule_id = ar.id
WHERE ai.resolved_at IS NULL
ORDER BY ai.triggered_at DESC;
```
**Indexes used:** `idx_alert_instances_unresolved`, `idx_alert_instances_rule_id`

---

## Data Volume Estimates & Partitioning

### Volume Estimates

| Table | Estimated Rows/Day | Rows/Month | Rows/Year | Notes |
|---|---|---|---|---|
| posts | 1,000 - 5,000 | 30K - 150K | 360K - 1.8M | Depends on brand volume; 5 platforms combined |
| sentiment_scores | 1,000 - 5,000 | 30K - 150K | 360K - 1.8M | 1:1 with posts (single analysis) |
| post_topics | 3,000 - 15,000 | 90K - 450K | 1M - 5.4M | ~3 topics per post average |
| topics | ~5/day (diminishing) | ~50 | ~200 | New topics slow down over time |
| alert_instances | 0-10 | 0-300 | 0-3,600 | Varies with alert configuration |
| reports | 1-2 | ~35 | ~420 | Daily + weekly + monthly |
| insights | 3-15 | ~150 | ~1,800 | ~5 per report + standalone |

### Partitioning Strategy

**For v1 (< 2M posts), partitioning is NOT required.** The index strategy above is sufficient. Standard PostgreSQL btree indexes on UUID PKs and timestamp columns will handle this volume with sub-millisecond query times.

**When to introduce partitioning (v2+):**
- When `posts` exceeds 5M rows, consider range-partitioning by `posted_at` (monthly partitions)
- When `sentiment_scores` exceeds 5M rows, partition by `analyzed_at` (monthly partitions)
- When `post_topics` exceeds 10M rows, partition by created_at

**Partition scheme (future):**
```sql
-- Example: partition posts by month
CREATE TABLE posts (
  ...
) PARTITION BY RANGE (posted_at);

CREATE TABLE posts_2025_01 PARTITION OF posts
  FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
```

### Data Retention

- **posts + sentiment_scores + post_topics:** Retain indefinitely for trend analysis (archive to cold storage after 2 years if needed)
- **alert_instances:** Retain for 1 year, then archive
- **reports:** Retain indefinitely
- **insights:** Retain for 1 year, older ones can be regenerated

### Soft Deletes vs Hard Deletes

**Decision: No soft deletes for v1.**

Rationale:
- Posts are ingested data -- if they need to be removed, it is a moderation action (out of scope per PRD)
- Competitors/platforms can be disabled via `enabled` flag -- this is equivalent to a "soft disable" without the complexity of `deleted_at` columns
- Alert rules can be disabled via `enabled` flag
- Keeping the schema simpler avoids needing `WHERE deleted_at IS NULL` on every query
- If soft deletes are needed later, add `deleted_at TIMESTAMPTZ` columns as a non-breaking migration

---

## Seed Data Plan

### Platforms (5 records)

| name | slug | icon_url | enabled |
|---|---|---|---|
| Twitter/X | twitter | /icons/twitter.svg | true |
| Instagram | instagram | /icons/instagram.svg | true |
| Facebook | facebook | /icons/facebook.svg | true |
| TikTok | tiktok | /icons/tiktok.svg | true |
| Reddit | reddit | /icons/reddit.svg | true |

### Default Platform Config
Each platform is seeded with a basic config JSONB:
```json
{
  "search_keywords": ["odido", "Odido"],
  "brand_handles": [],
  "hashtags": [],
  "rate_limit": { "requests_per_window": 100, "window_seconds": 900 },
  "last_cursor": null
}
```

### Common Topics (pre-seed ~15 topics)

| name | slug |
|---|---|
| Network Coverage | network-coverage |
| Customer Service | customer-service |
| Pricing | pricing |
| 5G | 5g |
| Data Plans | data-plans |
| Billing | billing |
| App Experience | app-experience |
| Store Experience | store-experience |
| Roaming | roaming |
| Internet Speed | internet-speed |
| Outage | outage |
| Promotions | promotions |
| Contract | contract |
| Porting | porting |
| General | general |

### Default Alert Rules (3 records)

| name | metric | threshold | comparison | window_minutes |
|---|---|---|---|---|
| High Negative Sentiment | negative_percentage | 30.0 | gt | 60 |
| Volume Spike | volume_spike | 200.0 | gt | 60 |
| Sentiment Drop | sentiment_drop | 15.0 | gt | 120 |

### Example Competitors (3 records, disabled by default)

| name | slug | keywords | enabled |
|---|---|---|---|
| KPN | kpn | ["KPN", "kpn", "@KPN"] | false |
| Vodafone NL | vodafone-nl | ["Vodafone", "vodafone", "@VodafoneNL"] | false |
| T-Mobile NL | tmobile-nl | ["T-Mobile", "tmobile", "@TMobileNL"] | false |

---

## Design Decisions Summary

1. **UUIDs for all PKs:** Consistent, avoids enumeration attacks, compatible with Supabase conventions.
2. **`timestamptz` everywhere:** All timestamps stored in UTC. Application layer handles timezone display.
3. **`updated_at` triggers:** Tables with `updated_at` use a trigger to auto-set on UPDATE.
4. **No soft deletes in v1:** Keep queries clean. Use `enabled` flags where "deactivation" is needed.
5. **Competitor = NULL for Odido:** Avoids a separate brands table. Simple WHERE NULL check separates Odido from competitors.
6. **Multiple sentiment_scores per post allowed:** Enables model version upgrades and re-analysis. Latest score determined by `analyzed_at DESC`.
7. **JSONB for flexible data:** Platform configs, post metadata, report content, and notification preferences all use JSONB for schema flexibility.
8. **Cascade deletes on analysis data:** Deleting a post cascades to sentiment_scores and post_topics. Deleting a report sets insight.report_id to NULL (preserves the insight).
9. **RLS read-open for data tables:** All authenticated users can read all posts, sentiment, topics, reports, insights. Write operations are backend-only (service role).
10. **Admin-gated management:** Only admins can modify platforms, competitors. Admins and executives can manage alert rules.
