-- ============================================================================
-- Odido Social Brand Sentiment Tool
-- Initial Database Schema Migration
-- ============================================================================
-- This migration creates the complete database schema for the Odido Sense
-- platform. It includes all enum types, tables, indexes, RLS policies,
-- helper functions, and seed data.
--
-- Designed for Supabase (PostgreSQL 15+).
-- All timestamps are stored as TIMESTAMPTZ (UTC).
-- All primary keys are UUIDs.
-- ============================================================================

-- ============================================================================
-- 1. EXTENSIONS
-- ============================================================================

-- Ensure the uuid extension is available (Supabase enables this by default)
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 2. ENUM TYPES
-- ============================================================================

-- Sentiment classification for social posts
CREATE TYPE sentiment_type AS ENUM ('positive', 'neutral', 'negative');

-- Report cadence/type
CREATE TYPE report_type AS ENUM ('daily', 'weekly', 'monthly', 'custom');

-- Insight severity levels
CREATE TYPE insight_severity AS ENUM ('info', 'warning', 'critical');

-- Insight categories
CREATE TYPE insight_category AS ENUM ('trend', 'anomaly', 'opportunity', 'risk');

-- Alert metrics that can be monitored
CREATE TYPE alert_metric AS ENUM (
  'negative_percentage',
  'positive_percentage',
  'volume_spike',
  'sentiment_drop',
  'mention_count'
);

-- Alert threshold comparison operators
CREATE TYPE alert_comparison AS ENUM ('gt', 'lt', 'eq', 'gte', 'lte');

-- User roles within the application
CREATE TYPE user_role AS ENUM ('marketing', 'customer_service', 'executive', 'admin');

-- ============================================================================
-- 3. HELPER FUNCTIONS
-- ============================================================================

-- Auto-update updated_at timestamp on row modification
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Get the current authenticated user's role from user_profiles
-- Returns NULL if no profile exists (user hasn't onboarded yet)
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS user_role AS $$
DECLARE
  v_role user_role;
BEGIN
  SELECT role INTO v_role
  FROM user_profiles
  WHERE user_id = auth.uid();
  RETURN v_role;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- ============================================================================
-- 4. TABLES
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 4.1 platforms
-- Social media platforms that the tool ingests data from.
-- Seeded with Twitter/X, Instagram, Facebook, TikTok, Reddit.
-- ---------------------------------------------------------------------------
CREATE TABLE platforms (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT NOT NULL,
  slug       TEXT NOT NULL UNIQUE,
  icon_url   TEXT,
  enabled    BOOLEAN NOT NULL DEFAULT TRUE,
  config     JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE platforms IS 'Social media platforms available for post ingestion';
COMMENT ON COLUMN platforms.slug IS 'URL-safe unique identifier (e.g., twitter, instagram)';
COMMENT ON COLUMN platforms.config IS 'Platform-specific config: search_keywords, brand_handles, hashtags, rate_limit, last_cursor';

CREATE TRIGGER set_platforms_updated_at
  BEFORE UPDATE ON platforms
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 4.2 competitors
-- Competitor brands tracked for sentiment benchmarking.
-- ---------------------------------------------------------------------------
CREATE TABLE competitors (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT NOT NULL,
  slug       TEXT NOT NULL UNIQUE,
  keywords   TEXT[] NOT NULL DEFAULT '{}'::text[],
  logo_url   TEXT,
  enabled    BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE competitors IS 'Competitor brands tracked for sentiment benchmarking against Odido';
COMMENT ON COLUMN competitors.keywords IS 'Array of search terms used to identify competitor mentions';

CREATE TRIGGER set_competitors_updated_at
  BEFORE UPDATE ON competitors
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 4.3 posts
-- All ingested social media posts (both Odido and competitor mentions).
-- competitor_id = NULL means this is an Odido mention.
-- competitor_id = <uuid> means this is a competitor mention.
-- ---------------------------------------------------------------------------
CREATE TABLE posts (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  platform_id   UUID NOT NULL REFERENCES platforms(id) ON DELETE RESTRICT,
  competitor_id UUID REFERENCES competitors(id) ON DELETE SET NULL,
  external_id   TEXT NOT NULL,
  author_handle TEXT,
  author_name   TEXT,
  content       TEXT NOT NULL,
  media_url     TEXT,
  post_url      TEXT,
  posted_at     TIMESTAMPTZ NOT NULL,
  ingested_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metadata      JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Prevent duplicate ingestion of the same post from the same platform
  CONSTRAINT uq_posts_platform_external UNIQUE (platform_id, external_id)
);

COMMENT ON TABLE posts IS 'Ingested social media posts from all platforms';
COMMENT ON COLUMN posts.competitor_id IS 'NULL = Odido mention; set = competitor mention';
COMMENT ON COLUMN posts.external_id IS 'The platform-native post/tweet/comment ID';
COMMENT ON COLUMN posts.metadata IS 'Platform-specific engagement data (likes, retweets, etc.)';
COMMENT ON COLUMN posts.posted_at IS 'When the post was originally published (UTC)';
COMMENT ON COLUMN posts.ingested_at IS 'When we ingested this post into the system (UTC)';

-- ON DELETE behavior:
-- platform_id: RESTRICT -- do not allow deleting a platform that has posts
-- competitor_id: SET NULL -- if a competitor is deleted, posts become "unaffiliated"
--                           (could also be treated as Odido mentions)

-- ---------------------------------------------------------------------------
-- 4.4 sentiment_scores
-- AI-generated sentiment analysis results for posts.
-- A post may have multiple scores if re-analyzed with a newer model version.
-- The latest score is determined by ORDER BY analyzed_at DESC LIMIT 1.
-- ---------------------------------------------------------------------------
CREATE TABLE sentiment_scores (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id       UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  sentiment     sentiment_type NOT NULL,
  confidence    REAL NOT NULL,
  model_version TEXT NOT NULL,
  analyzed_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Confidence must be between 0 and 1
  CONSTRAINT chk_sentiment_confidence CHECK (confidence >= 0.0 AND confidence <= 1.0)
);

COMMENT ON TABLE sentiment_scores IS 'AI sentiment classifications for posts';
COMMENT ON COLUMN sentiment_scores.confidence IS 'Model confidence score between 0.0 and 1.0';
COMMENT ON COLUMN sentiment_scores.model_version IS 'Identifier for the AI model version (e.g., claude-3-sonnet-20240229)';

-- ---------------------------------------------------------------------------
-- 4.5 topics
-- Universe of extracted topic/theme tags.
-- Topics are created on-the-fly during analysis and reused across posts.
-- ---------------------------------------------------------------------------
CREATE TABLE topics (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT NOT NULL,
  slug       TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE topics IS 'Topic/theme tags extracted from social posts by AI analysis';

-- ---------------------------------------------------------------------------
-- 4.6 post_topics
-- Join table: many-to-many relationship between posts and topics.
-- ---------------------------------------------------------------------------
CREATE TABLE post_topics (
  post_id    UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  topic_id   UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  PRIMARY KEY (post_id, topic_id)
);

COMMENT ON TABLE post_topics IS 'Many-to-many join between posts and their extracted topics';

-- ---------------------------------------------------------------------------
-- 4.7 user_profiles
-- Application-specific profile data extending Supabase auth.users.
-- Each Supabase auth user has exactly one profile.
-- ---------------------------------------------------------------------------
CREATE TABLE user_profiles (
  id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                  UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  role                     user_role NOT NULL DEFAULT 'marketing',
  display_name             TEXT,
  avatar_url               TEXT,
  notification_preferences JSONB NOT NULL DEFAULT '{
    "email_enabled": true,
    "email_frequency": "daily",
    "alert_severities": ["warning", "critical"],
    "digest_time": "09:00",
    "channels": {
      "email": true,
      "in_app": true,
      "webhook": false
    }
  }'::jsonb,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE user_profiles IS 'User profile extensions with role and notification preferences';
COMMENT ON COLUMN user_profiles.user_id IS 'References auth.users(id) -- one profile per auth user';
COMMENT ON COLUMN user_profiles.role IS 'Functional role: marketing, customer_service, executive, or admin';

CREATE TRIGGER set_user_profiles_updated_at
  BEFORE UPDATE ON user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 4.8 alert_rules
-- User-configured rules that define when alert notifications should fire.
-- ---------------------------------------------------------------------------
CREATE TABLE alert_rules (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name            TEXT NOT NULL,
  metric          alert_metric NOT NULL,
  threshold       REAL NOT NULL,
  comparison      alert_comparison NOT NULL,
  window_minutes  INTEGER NOT NULL,
  enabled         BOOLEAN NOT NULL DEFAULT TRUE,
  notify_email    TEXT,
  notify_webhook  TEXT,
  created_by      UUID REFERENCES user_profiles(id) ON DELETE SET NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Window must be positive
  CONSTRAINT chk_alert_rules_window CHECK (window_minutes > 0)
);

COMMENT ON TABLE alert_rules IS 'Alert rules that define conditions for triggering notifications';
COMMENT ON COLUMN alert_rules.window_minutes IS 'Time window in minutes over which the metric is evaluated';
COMMENT ON COLUMN alert_rules.notify_email IS 'Email address to send notification to (NULL = no email)';
COMMENT ON COLUMN alert_rules.notify_webhook IS 'Webhook URL to POST notification to (NULL = no webhook)';

CREATE TRIGGER set_alert_rules_updated_at
  BEFORE UPDATE ON alert_rules
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 4.9 alert_instances
-- Records of actual alert triggers. Each row = one time a rule fired.
-- Status is derived: active (no ack, no resolve), acknowledged, resolved.
-- ---------------------------------------------------------------------------
CREATE TABLE alert_instances (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  alert_rule_id   UUID NOT NULL REFERENCES alert_rules(id) ON DELETE CASCADE,
  triggered_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metric_value    REAL NOT NULL,
  resolved_at     TIMESTAMPTZ,
  acknowledged_by UUID REFERENCES user_profiles(id) ON DELETE SET NULL,
  metadata        JSONB NOT NULL DEFAULT '{}'::jsonb
);

COMMENT ON TABLE alert_instances IS 'Individual alert trigger events';
COMMENT ON COLUMN alert_instances.resolved_at IS 'NULL = alert is still active or acknowledged but not resolved';
COMMENT ON COLUMN alert_instances.acknowledged_by IS 'user_profiles.id of the user who acknowledged this alert';
COMMENT ON COLUMN alert_instances.metadata IS 'Context: window_start, window_end, sample_posts, human-readable description';

-- ---------------------------------------------------------------------------
-- 4.10 reports
-- Generated reports (daily, weekly, monthly summaries).
-- Content is stored as structured JSONB.
-- ---------------------------------------------------------------------------
CREATE TABLE reports (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title        TEXT NOT NULL,
  type         report_type NOT NULL,
  content      JSONB NOT NULL DEFAULT '{}'::jsonb,
  generated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  period_start TIMESTAMPTZ NOT NULL,
  period_end   TIMESTAMPTZ NOT NULL,
  created_by   UUID REFERENCES user_profiles(id) ON DELETE SET NULL,

  -- Ensure valid date range
  CONSTRAINT chk_reports_period CHECK (period_start < period_end)
);

COMMENT ON TABLE reports IS 'Generated sentiment reports (daily/weekly/monthly summaries)';
COMMENT ON COLUMN reports.content IS 'Structured JSON: executive_summary, sentiment_breakdown, top_topics, top_posts, comparison, competitor data, ai_insights';
COMMENT ON COLUMN reports.created_by IS 'NULL = system-generated; set = user-requested custom report';

-- ---------------------------------------------------------------------------
-- 4.11 insights
-- Individual AI-generated insights, optionally linked to a report.
-- ---------------------------------------------------------------------------
CREATE TABLE insights (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id    UUID REFERENCES reports(id) ON DELETE SET NULL,
  content      TEXT NOT NULL,
  category     insight_category NOT NULL,
  severity     insight_severity NOT NULL DEFAULT 'info',
  generated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metadata     JSONB NOT NULL DEFAULT '{}'::jsonb
);

COMMENT ON TABLE insights IS 'AI-generated actionable insights about brand sentiment';
COMMENT ON COLUMN insights.report_id IS 'NULL = standalone insight; set = generated as part of a report';
COMMENT ON COLUMN insights.category IS 'trend, anomaly, opportunity, or risk';

-- ============================================================================
-- 5. INDEXES
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 5.1 posts indexes
-- ---------------------------------------------------------------------------

-- Filter posts by platform (e.g., show only Twitter posts)
CREATE INDEX idx_posts_platform_id ON posts (platform_id);

-- Distinguish Odido vs competitor posts (most dashboard queries use this)
CREATE INDEX idx_posts_competitor_id ON posts (competitor_id);

-- Time-range queries: the single most important filter on dashboards
CREATE INDEX idx_posts_posted_at ON posts (posted_at DESC);

-- Finding recently ingested posts for the analysis pipeline
CREATE INDEX idx_posts_ingested_at ON posts (ingested_at DESC);

-- Composite: Odido posts in a date range (the most common dashboard query pattern)
-- PostgreSQL can use this for WHERE competitor_id IS NULL AND posted_at >= X
CREATE INDEX idx_posts_competitor_posted ON posts (competitor_id, posted_at DESC);

-- ---------------------------------------------------------------------------
-- 5.2 sentiment_scores indexes
-- ---------------------------------------------------------------------------

-- JOIN from posts to sentiment_scores (used on every dashboard query)
CREATE INDEX idx_sentiment_post_id ON sentiment_scores (post_id);

-- Filter by sentiment type for pie charts, filtered feeds
CREATE INDEX idx_sentiment_sentiment ON sentiment_scores (sentiment);

-- Find latest analyses, unprocessed posts
CREATE INDEX idx_sentiment_analyzed_at ON sentiment_scores (analyzed_at DESC);

-- Get the latest sentiment score per post efficiently (covers the LATERAL join pattern)
CREATE INDEX idx_sentiment_post_analyzed ON sentiment_scores (post_id, analyzed_at DESC);

-- ---------------------------------------------------------------------------
-- 5.3 post_topics indexes
-- ---------------------------------------------------------------------------

-- Reverse lookup: find all posts for a given topic (PK already covers post_id lookups)
CREATE INDEX idx_post_topics_topic_id ON post_topics (topic_id);

-- ---------------------------------------------------------------------------
-- 5.4 alert_instances indexes
-- ---------------------------------------------------------------------------

-- List all instances for a given rule
CREATE INDEX idx_alert_instances_rule_id ON alert_instances (alert_rule_id);

-- Show recent alerts on the alerts page
CREATE INDEX idx_alert_instances_triggered ON alert_instances (triggered_at DESC);

-- Fast lookup of active/unresolved alerts (partial index for efficiency)
CREATE INDEX idx_alert_instances_unresolved ON alert_instances (triggered_at DESC)
  WHERE resolved_at IS NULL;

-- ---------------------------------------------------------------------------
-- 5.5 reports indexes
-- ---------------------------------------------------------------------------

-- Filter reports by cadence (daily, weekly, monthly)
CREATE INDEX idx_reports_type ON reports (type);

-- Show latest reports first
CREATE INDEX idx_reports_generated_at ON reports (generated_at DESC);

-- ---------------------------------------------------------------------------
-- 5.6 insights indexes
-- ---------------------------------------------------------------------------

-- Filter by severity for dashboard (critical/warning)
CREATE INDEX idx_insights_severity ON insights (severity);

-- Show latest insights first
CREATE INDEX idx_insights_generated_at ON insights (generated_at DESC);

-- Fetch all insights for a given report
CREATE INDEX idx_insights_report_id ON insights (report_id);

-- ============================================================================
-- 6. ROW LEVEL SECURITY
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE platforms ENABLE ROW LEVEL SECURITY;
ALTER TABLE competitors ENABLE ROW LEVEL SECURITY;
ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE sentiment_scores ENABLE ROW LEVEL SECURITY;
ALTER TABLE topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE post_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE alert_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE alert_instances ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE insights ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------------------
-- 6.1 user_profiles RLS
-- Users can read/update their own profile. Admins can read all profiles.
-- ---------------------------------------------------------------------------

CREATE POLICY "users_read_own_profile"
  ON user_profiles FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "admins_read_all_profiles"
  ON user_profiles FOR SELECT
  TO authenticated
  USING (get_user_role() = 'admin');

CREATE POLICY "users_insert_own_profile"
  ON user_profiles FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "users_update_own_profile"
  ON user_profiles FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 6.2 platforms RLS
-- All authenticated users can read. Admins can manage (insert, update, delete).
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_platforms"
  ON platforms FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "admins_insert_platforms"
  ON platforms FOR INSERT
  TO authenticated
  WITH CHECK (get_user_role() = 'admin');

CREATE POLICY "admins_update_platforms"
  ON platforms FOR UPDATE
  TO authenticated
  USING (get_user_role() = 'admin')
  WITH CHECK (get_user_role() = 'admin');

CREATE POLICY "admins_delete_platforms"
  ON platforms FOR DELETE
  TO authenticated
  USING (get_user_role() = 'admin');

-- ---------------------------------------------------------------------------
-- 6.3 competitors RLS
-- All authenticated users can read. Admins can manage.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_competitors"
  ON competitors FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "admins_insert_competitors"
  ON competitors FOR INSERT
  TO authenticated
  WITH CHECK (get_user_role() = 'admin');

CREATE POLICY "admins_update_competitors"
  ON competitors FOR UPDATE
  TO authenticated
  USING (get_user_role() = 'admin')
  WITH CHECK (get_user_role() = 'admin');

CREATE POLICY "admins_delete_competitors"
  ON competitors FOR DELETE
  TO authenticated
  USING (get_user_role() = 'admin');

-- ---------------------------------------------------------------------------
-- 6.4 posts RLS
-- All authenticated users can read. Writes happen via service role (server actions).
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_posts"
  ON posts FOR SELECT
  TO authenticated
  USING (true);

-- No INSERT/UPDATE/DELETE policies for authenticated users.
-- Posts are written by backend cron/server actions using the service role key.

-- ---------------------------------------------------------------------------
-- 6.5 sentiment_scores RLS
-- All authenticated users can read. Writes happen via service role.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_sentiments"
  ON sentiment_scores FOR SELECT
  TO authenticated
  USING (true);

-- ---------------------------------------------------------------------------
-- 6.6 topics RLS
-- All authenticated users can read. Writes happen via service role.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_topics"
  ON topics FOR SELECT
  TO authenticated
  USING (true);

-- ---------------------------------------------------------------------------
-- 6.7 post_topics RLS
-- All authenticated users can read. Writes happen via service role.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_post_topics"
  ON post_topics FOR SELECT
  TO authenticated
  USING (true);

-- ---------------------------------------------------------------------------
-- 6.8 alert_rules RLS
-- All authenticated users can read. Admins and executives can manage.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_alert_rules"
  ON alert_rules FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "admins_executives_insert_alert_rules"
  ON alert_rules FOR INSERT
  TO authenticated
  WITH CHECK (get_user_role() IN ('admin', 'executive'));

CREATE POLICY "admins_executives_update_alert_rules"
  ON alert_rules FOR UPDATE
  TO authenticated
  USING (get_user_role() IN ('admin', 'executive'))
  WITH CHECK (get_user_role() IN ('admin', 'executive'));

CREATE POLICY "admins_executives_delete_alert_rules"
  ON alert_rules FOR DELETE
  TO authenticated
  USING (get_user_role() IN ('admin', 'executive'));

-- ---------------------------------------------------------------------------
-- 6.9 alert_instances RLS
-- All authenticated users can read. Authenticated users can update (acknowledge).
-- Insert happens via service role (alert evaluation engine).
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_alert_instances"
  ON alert_instances FOR SELECT
  TO authenticated
  USING (true);

-- Allow any authenticated user to acknowledge an alert (UPDATE acknowledged_by, resolved_at)
CREATE POLICY "authenticated_acknowledge_alerts"
  ON alert_instances FOR UPDATE
  TO authenticated
  USING (true)
  WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- 6.10 reports RLS
-- All authenticated users can read. Writes happen via service role.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_reports"
  ON reports FOR SELECT
  TO authenticated
  USING (true);

-- ---------------------------------------------------------------------------
-- 6.11 insights RLS
-- All authenticated users can read. Writes happen via service role.
-- ---------------------------------------------------------------------------

CREATE POLICY "authenticated_read_insights"
  ON insights FOR SELECT
  TO authenticated
  USING (true);

-- ============================================================================
-- 7. VIEWS (Optional convenience views)
-- ============================================================================

-- View: latest sentiment per post (avoids repeated LATERAL JOIN pattern)
-- This is a regular view, not materialized, so it's always up-to-date.
CREATE OR REPLACE VIEW v_post_latest_sentiment AS
SELECT DISTINCT ON (ss.post_id)
  ss.post_id,
  ss.id AS sentiment_score_id,
  ss.sentiment,
  ss.confidence,
  ss.model_version,
  ss.analyzed_at
FROM sentiment_scores ss
ORDER BY ss.post_id, ss.analyzed_at DESC;

COMMENT ON VIEW v_post_latest_sentiment IS 'Convenience view returning only the most recent sentiment score per post';

-- View: enriched posts with platform, competitor, and latest sentiment
CREATE OR REPLACE VIEW v_posts_enriched AS
SELECT
  p.id,
  p.platform_id,
  pl.name AS platform_name,
  pl.slug AS platform_slug,
  pl.icon_url AS platform_icon_url,
  p.competitor_id,
  c.name AS competitor_name,
  c.slug AS competitor_slug,
  p.external_id,
  p.author_handle,
  p.author_name,
  p.content,
  p.media_url,
  p.post_url,
  p.posted_at,
  p.ingested_at,
  p.metadata,
  ls.sentiment,
  ls.confidence,
  ls.model_version,
  ls.analyzed_at AS sentiment_analyzed_at
FROM posts p
JOIN platforms pl ON p.platform_id = pl.id
LEFT JOIN competitors c ON p.competitor_id = c.id
LEFT JOIN v_post_latest_sentiment ls ON p.id = ls.post_id;

COMMENT ON VIEW v_posts_enriched IS 'Posts joined with platform info, competitor info, and latest sentiment score';

-- ============================================================================
-- 8. SEED DATA
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 8.1 Seed platforms
-- ---------------------------------------------------------------------------
INSERT INTO platforms (name, slug, icon_url, enabled, config) VALUES
  (
    'Twitter/X',
    'twitter',
    '/icons/twitter.svg',
    TRUE,
    '{
      "search_keywords": ["odido", "Odido", "odido.nl"],
      "brand_handles": ["@odido", "@OdidoNL"],
      "hashtags": ["#odido", "#OdidoNL"],
      "rate_limit": {"requests_per_window": 300, "window_seconds": 900},
      "last_cursor": null
    }'::jsonb
  ),
  (
    'Instagram',
    'instagram',
    '/icons/instagram.svg',
    TRUE,
    '{
      "search_keywords": ["odido", "Odido"],
      "brand_handles": ["@odido"],
      "hashtags": ["#odido", "#OdidoNL"],
      "rate_limit": {"requests_per_window": 200, "window_seconds": 3600},
      "last_cursor": null
    }'::jsonb
  ),
  (
    'Facebook',
    'facebook',
    '/icons/facebook.svg',
    TRUE,
    '{
      "search_keywords": ["odido", "Odido"],
      "brand_handles": [],
      "hashtags": [],
      "rate_limit": {"requests_per_window": 200, "window_seconds": 3600},
      "last_cursor": null
    }'::jsonb
  ),
  (
    'TikTok',
    'tiktok',
    '/icons/tiktok.svg',
    TRUE,
    '{
      "search_keywords": ["odido", "Odido"],
      "brand_handles": ["@odido"],
      "hashtags": ["#odido"],
      "rate_limit": {"requests_per_window": 100, "window_seconds": 900},
      "last_cursor": null
    }'::jsonb
  ),
  (
    'Reddit',
    'reddit',
    '/icons/reddit.svg',
    TRUE,
    '{
      "search_keywords": ["odido", "Odido"],
      "brand_handles": [],
      "hashtags": [],
      "rate_limit": {"requests_per_window": 60, "window_seconds": 60},
      "last_cursor": null
    }'::jsonb
  );

-- ---------------------------------------------------------------------------
-- 8.2 Seed common topics
-- These are pre-populated topic tags that are likely to appear frequently
-- for a telecom brand. The AI analysis pipeline will create additional topics
-- on the fly as needed.
-- ---------------------------------------------------------------------------
INSERT INTO topics (name, slug) VALUES
  ('Network Coverage', 'network-coverage'),
  ('Customer Service', 'customer-service'),
  ('Pricing', 'pricing'),
  ('5G', '5g'),
  ('Data Plans', 'data-plans'),
  ('Billing', 'billing'),
  ('App Experience', 'app-experience'),
  ('Store Experience', 'store-experience'),
  ('Roaming', 'roaming'),
  ('Internet Speed', 'internet-speed'),
  ('Outage', 'outage'),
  ('Promotions', 'promotions'),
  ('Contract', 'contract'),
  ('Porting', 'porting'),
  ('General', 'general');

-- ---------------------------------------------------------------------------
-- 8.3 Seed example competitors (disabled by default)
-- Admins can enable these and add more through the settings UI.
-- ---------------------------------------------------------------------------
INSERT INTO competitors (name, slug, keywords, logo_url, enabled) VALUES
  (
    'KPN',
    'kpn',
    ARRAY['KPN', 'kpn', '@KPN', '#KPN'],
    '/icons/competitors/kpn.svg',
    FALSE
  ),
  (
    'Vodafone NL',
    'vodafone-nl',
    ARRAY['Vodafone', 'vodafone', '@VodafoneNL', '#Vodafone'],
    '/icons/competitors/vodafone.svg',
    FALSE
  ),
  (
    'T-Mobile NL',
    'tmobile-nl',
    ARRAY['T-Mobile', 'tmobile', 'T-mobile', '@TMobileNL', '#TMobile'],
    '/icons/competitors/tmobile.svg',
    FALSE
  );

-- ---------------------------------------------------------------------------
-- 8.4 Seed default alert rules
-- These provide sensible defaults that teams can customize.
-- created_by is NULL because they are system-generated.
-- ---------------------------------------------------------------------------
INSERT INTO alert_rules (name, metric, threshold, comparison, window_minutes, enabled, notify_email, notify_webhook) VALUES
  (
    'High Negative Sentiment',
    'negative_percentage',
    30.0,
    'gt',
    60,
    TRUE,
    NULL,
    NULL
  ),
  (
    'Volume Spike',
    'volume_spike',
    200.0,
    'gt',
    60,
    TRUE,
    NULL,
    NULL
  ),
  (
    'Rapid Sentiment Drop',
    'sentiment_drop',
    15.0,
    'gt',
    120,
    TRUE,
    NULL,
    NULL
  );

-- ============================================================================
-- 9. GRANTS
-- ============================================================================
-- In Supabase, the `anon` and `authenticated` roles are managed automatically.
-- The service_role key bypasses RLS entirely.
-- These grants ensure the authenticated role can access all tables through RLS.

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- Grant INSERT/UPDATE on tables that authenticated users can write to
GRANT INSERT ON user_profiles TO authenticated;
GRANT UPDATE ON user_profiles TO authenticated;

GRANT INSERT, UPDATE, DELETE ON alert_rules TO authenticated;

GRANT UPDATE ON alert_instances TO authenticated;

GRANT INSERT, UPDATE, DELETE ON platforms TO authenticated;
GRANT INSERT, UPDATE, DELETE ON competitors TO authenticated;

-- ============================================================================
-- MIGRATION COMPLETE
-- ============================================================================
-- Summary:
--   7 enum types created
--   11 tables created
--   2 convenience views created
--   17 additional indexes created
--   22 RLS policies created
--   5 platforms seeded
--   15 topics seeded
--   3 competitors seeded (disabled)
--   3 default alert rules seeded
-- ============================================================================
