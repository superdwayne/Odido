# PRD: Odido Social Brand Sentiment Tool

## Introduction

A comprehensive social brand sentiment platform for Odido that monitors, analyzes, and acts on brand perception across major social media platforms. The tool ingests posts mentioning Odido (and competitors) from Twitter/X, Instagram, Facebook, TikTok, and Reddit, classifies sentiment using AI, and surfaces actionable insights through role-specific dashboards. It serves marketing, customer service, and executive teams with real-time monitoring, alerting, trend analysis, competitor benchmarking, AI-generated insights, automated reports, and response suggestions.

## Goals

- Ingest and normalize social posts from 5 platforms (Twitter/X, Instagram, Facebook, TikTok, Reddit)
- Classify sentiment (positive, neutral, negative) with AI, including topic/theme extraction
- Provide real-time dashboards tailored to marketing, customer service, and executive users
- Alert teams when negative sentiment spikes or anomalies are detected
- Track sentiment trends over time with historical analysis
- Compare Odido brand sentiment against configurable competitors
- Generate AI-powered insights and periodic reports automatically
- Suggest responses to negative/high-priority social posts

## User Stories

---

### US-001: Core database schema — posts and sources
**Description:** As a developer, I need database tables to store ingested social posts and platform source configurations so data can be persisted and queried.

**Acceptance Criteria:**
- [ ] Create `platforms` table (id, name, slug, icon_url, enabled, created_at)
- [ ] Create `posts` table (id, platform_id, external_id, author_handle, author_name, content, media_url, post_url, posted_at, ingested_at, metadata jsonb)
- [ ] Seed `platforms` with Twitter/X, Instagram, Facebook, TikTok, Reddit
- [ ] Add unique constraint on (platform_id, external_id) to prevent duplicates
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-002: Database schema — sentiment and topics
**Description:** As a developer, I need tables to store sentiment classifications and extracted topics so analysis results are queryable.

**Acceptance Criteria:**
- [ ] Create `sentiment_scores` table (id, post_id FK, sentiment enum ['positive','neutral','negative'], confidence float, model_version, analyzed_at)
- [ ] Create `topics` table (id, name, slug, created_at)
- [ ] Create `post_topics` join table (post_id, topic_id)
- [ ] Add index on sentiment_scores(sentiment) and sentiment_scores(analyzed_at)
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-003: Database schema — competitors
**Description:** As a developer, I need a competitors table and the ability to tag posts as relating to a competitor so we can benchmark.

**Acceptance Criteria:**
- [ ] Create `competitors` table (id, name, slug, keywords text[], logo_url, enabled, created_at)
- [ ] Add `competitor_id` nullable FK column to `posts` table (null = Odido, set = competitor)
- [ ] Add index on posts(competitor_id)
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-004: Database schema — alerts and thresholds
**Description:** As a developer, I need tables for alert rules and triggered alert instances so the system can detect and record anomalies.

**Acceptance Criteria:**
- [ ] Create `alert_rules` table (id, name, metric enum, threshold float, comparison enum ['gt','lt','eq'], window_minutes int, enabled, notify_email, notify_webhook, created_at)
- [ ] Create `alert_instances` table (id, alert_rule_id FK, triggered_at, metric_value float, resolved_at, acknowledged_by)
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-005: Database schema — reports and insights
**Description:** As a developer, I need tables to store generated reports and AI insights so they can be viewed historically.

**Acceptance Criteria:**
- [ ] Create `reports` table (id, title, type enum ['daily','weekly','monthly','custom'], content jsonb, generated_at, period_start, period_end)
- [ ] Create `insights` table (id, report_id nullable FK, content text, category, severity enum ['info','warning','critical'], generated_at)
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-006: Database schema — user preferences and roles
**Description:** As a developer, I need user profile extensions for role and dashboard preferences so the app can personalize per user type.

**Acceptance Criteria:**
- [ ] Create `user_profiles` table (id, user_id FK to auth.users, role enum ['marketing','customer_service','executive','admin'], display_name, notification_preferences jsonb, created_at)
- [ ] Add RLS policies: users can read/update their own profile, admins can read all
- [ ] Generate and run migration successfully
- [ ] Typecheck passes

### US-007: Social ingestion — abstraction layer and server actions
**Description:** As a developer, I need a platform-agnostic ingestion interface so each platform adapter can be plugged in consistently.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/types.ts` with `SocialPost` normalized interface and `PlatformAdapter` interface (fetchPosts, normalizePosts)
- [ ] Create `/lib/ingestion/ingest.ts` server action that accepts a platform slug, fetches posts via adapter, and upserts into `posts` table
- [ ] Add error handling for API failures with structured error responses
- [ ] Typecheck passes

### US-008: Social ingestion — Twitter/X adapter
**Description:** As a developer, I need a Twitter/X adapter so we can ingest tweets mentioning Odido and competitors.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/adapters/twitter.ts` implementing `PlatformAdapter`
- [ ] Use Twitter API v2 search endpoint with configurable search terms
- [ ] Normalize tweets into `SocialPost` format (handle, content, media, url, timestamp)
- [ ] Handle pagination for batch ingestion
- [ ] Store API key in environment variable `TWITTER_BEARER_TOKEN`
- [ ] Typecheck passes

### US-009: Social ingestion — Instagram adapter
**Description:** As a developer, I need an Instagram adapter to ingest posts and comments mentioning Odido.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/adapters/instagram.ts` implementing `PlatformAdapter`
- [ ] Use Instagram Graph API / hashtag search endpoints
- [ ] Normalize posts into `SocialPost` format
- [ ] Handle pagination
- [ ] Store credentials in environment variables
- [ ] Typecheck passes

### US-010: Social ingestion — Facebook adapter
**Description:** As a developer, I need a Facebook adapter to ingest public posts and page mentions.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/adapters/facebook.ts` implementing `PlatformAdapter`
- [ ] Use Facebook Graph API for page mentions and public post search
- [ ] Normalize posts into `SocialPost` format
- [ ] Handle pagination
- [ ] Store credentials in environment variables
- [ ] Typecheck passes

### US-011: Social ingestion — TikTok adapter
**Description:** As a developer, I need a TikTok adapter to ingest videos and comments mentioning Odido.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/adapters/tiktok.ts` implementing `PlatformAdapter`
- [ ] Use TikTok Research API for keyword-based video search
- [ ] Normalize posts into `SocialPost` format
- [ ] Handle pagination
- [ ] Store credentials in environment variables
- [ ] Typecheck passes

### US-012: Social ingestion — Reddit adapter
**Description:** As a developer, I need a Reddit adapter to ingest posts and comments from relevant subreddits.

**Acceptance Criteria:**
- [ ] Create `/lib/ingestion/adapters/reddit.ts` implementing `PlatformAdapter`
- [ ] Use Reddit API for subreddit search and keyword matching
- [ ] Normalize posts into `SocialPost` format
- [ ] Handle pagination
- [ ] Store credentials in environment variables
- [ ] Typecheck passes

### US-013: AI sentiment classification pipeline
**Description:** As a developer, I need an AI-powered pipeline that classifies ingested posts by sentiment and extracts topics so posts are enriched with analysis.

**Acceptance Criteria:**
- [ ] Create `/lib/analysis/sentiment.ts` with `classifyPost(content: string)` function
- [ ] Use Claude API (or OpenAI) to classify sentiment as positive/neutral/negative with confidence score
- [ ] Extract up to 5 topic tags per post
- [ ] Create server action `analyzeUnprocessedPosts` that fetches posts without sentiment scores and processes them in batches
- [ ] Upsert results into `sentiment_scores` and `post_topics` tables
- [ ] Typecheck passes

### US-014: Scheduled ingestion and analysis cron
**Description:** As a developer, I need scheduled jobs to periodically ingest new posts and run sentiment analysis so the system stays up to date.

**Acceptance Criteria:**
- [ ] Create `/app/api/cron/ingest/route.ts` API route that runs ingestion for all enabled platforms
- [ ] Create `/app/api/cron/analyze/route.ts` API route that runs sentiment analysis on unprocessed posts
- [ ] Both routes verify a `CRON_SECRET` header for security
- [ ] Add instructions in README for setting up Vercel Cron or external scheduler
- [ ] Typecheck passes

### US-015: App layout, navigation, and auth
**Description:** As a user, I want a clean app shell with sidebar navigation and authentication so I can securely access the tool.

**Acceptance Criteria:**
- [ ] Create app layout with sidebar navigation: Dashboard, Trends, Competitors, Alerts, Reports, Settings
- [ ] Integrate Supabase Auth (email/password login)
- [ ] Redirect unauthenticated users to login page
- [ ] Show user role badge in sidebar
- [ ] Responsive sidebar (collapsible on mobile)
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-016: Real-time sentiment dashboard — summary cards
**Description:** As a marketing/executive user, I want to see high-level sentiment KPIs at a glance so I know the current brand health.

**Acceptance Criteria:**
- [ ] Create `/app/dashboard/page.tsx` with summary cards
- [ ] Cards: Total Posts (24h), Sentiment Split (% positive/neutral/negative), Average Confidence, Most Active Platform
- [ ] Fetch data via server action from `posts` + `sentiment_scores` tables
- [ ] Cards update on page load (SSR)
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-017: Real-time sentiment dashboard — sentiment pie chart
**Description:** As a user, I want a visual sentiment breakdown so I can quickly understand the overall distribution.

**Acceptance Criteria:**
- [ ] Add sentiment pie/donut chart to dashboard page
- [ ] Use a charting library (e.g., Recharts or Chart.js)
- [ ] Chart shows positive (green), neutral (gray), negative (red) segments with percentages
- [ ] Configurable time range selector (24h, 7d, 30d)
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-018: Real-time sentiment dashboard — recent posts feed
**Description:** As a customer service user, I want to see the latest posts with their sentiment so I can quickly spot issues.

**Acceptance Criteria:**
- [ ] Add scrollable recent posts feed to dashboard (latest 50 posts)
- [ ] Each post card shows: platform icon, author, content preview, sentiment badge (colored), timestamp
- [ ] Clicking a post opens the original URL in a new tab
- [ ] Filter feed by sentiment (all/positive/neutral/negative)
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-019: Historical trend analysis page
**Description:** As a marketing user, I want to see sentiment trends over time so I can correlate with campaigns and events.

**Acceptance Criteria:**
- [ ] Create `/app/trends/page.tsx` with line chart showing sentiment over time
- [ ] X-axis: dates, Y-axis: count or percentage of each sentiment type
- [ ] Date range picker (default: last 30 days)
- [ ] Group by day/week/month toggle
- [ ] Server action to aggregate sentiment_scores by time bucket
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-020: Historical trends — topic breakdown
**Description:** As a marketing user, I want to see which topics are trending and their sentiment so I can understand what drives perception.

**Acceptance Criteria:**
- [ ] Add topic bar chart / word cloud to trends page
- [ ] Show top 10 topics by volume with sentiment color coding
- [ ] Clicking a topic filters the trend line to posts with that topic
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-021: Competitor comparison page
**Description:** As a marketing user, I want to compare Odido's sentiment against competitors so I can benchmark performance.

**Acceptance Criteria:**
- [ ] Create `/app/competitors/page.tsx`
- [ ] Show side-by-side sentiment breakdown for Odido vs each enabled competitor
- [ ] Grouped bar chart comparing positive/neutral/negative percentages
- [ ] Date range selector
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-022: Competitor management settings
**Description:** As an admin, I want to add/edit/remove competitors and their tracking keywords so the system knows what to monitor.

**Acceptance Criteria:**
- [ ] Create `/app/settings/competitors/page.tsx`
- [ ] Form to add competitor: name, keywords (comma-separated), logo upload
- [ ] List existing competitors with edit/delete actions
- [ ] Server actions for CRUD on `competitors` table
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-023: Alert rules configuration page
**Description:** As a team lead, I want to configure alert rules so I'm notified when sentiment crosses thresholds.

**Acceptance Criteria:**
- [ ] Create `/app/alerts/page.tsx` with list of existing rules and "Add Rule" button
- [ ] Rule form: name, metric (negative %, positive %, volume spike), comparison (above/below), threshold value, time window, notification method (email/webhook)
- [ ] Server actions for CRUD on `alert_rules`
- [ ] Toggle to enable/disable each rule
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-024: Alert evaluation engine
**Description:** As a developer, I need background logic that evaluates alert rules against current metrics and creates alert instances.

**Acceptance Criteria:**
- [ ] Create `/lib/alerts/evaluate.ts` with `evaluateAlertRules()` function
- [ ] Query current metric values per rule's time window
- [ ] Compare against threshold and create `alert_instances` row when triggered
- [ ] Create `/app/api/cron/alerts/route.ts` to run evaluation on schedule
- [ ] Secure with `CRON_SECRET`
- [ ] Typecheck passes

### US-025: Alert notifications — email and webhook
**Description:** As a team lead, I want to receive notifications when alerts fire so I can respond quickly.

**Acceptance Criteria:**
- [ ] Create `/lib/alerts/notify.ts` with `sendAlertNotification(alertInstance, rule)` function
- [ ] Support email notification via Resend or similar service
- [ ] Support webhook notification (POST JSON payload to configured URL)
- [ ] Call notification function when alert instance is created
- [ ] Typecheck passes

### US-026: Alert history and acknowledgment UI
**Description:** As a user, I want to see triggered alerts and acknowledge them so the team knows someone is handling it.

**Acceptance Criteria:**
- [ ] Add alert history tab to `/app/alerts/page.tsx`
- [ ] Show list: rule name, triggered time, metric value, status (active/acknowledged/resolved)
- [ ] "Acknowledge" button sets `acknowledged_by` to current user
- [ ] Filter by status
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-027: AI-generated insights engine
**Description:** As a developer, I need an AI pipeline that generates periodic insights summarizing trends, anomalies, and recommendations.

**Acceptance Criteria:**
- [ ] Create `/lib/analysis/insights.ts` with `generateInsights(periodStart, periodEnd)` function
- [ ] Use Claude API to analyze aggregated sentiment data and produce 3-5 actionable insights
- [ ] Each insight has: content text, category (trend/anomaly/opportunity/risk), severity (info/warning/critical)
- [ ] Store in `insights` table
- [ ] Typecheck passes

### US-028: Insights display panel
**Description:** As an executive user, I want to see AI-generated insights on the dashboard so I get actionable takeaways without digging into data.

**Acceptance Criteria:**
- [ ] Add insights panel to dashboard page (collapsible section)
- [ ] Show latest 5 insights with severity badges (info=blue, warning=yellow, critical=red)
- [ ] Each insight shows category tag and generated timestamp
- [ ] "View All" link to full insights history page
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-029: Automated report generation
**Description:** As a developer, I need a pipeline that generates daily/weekly/monthly reports summarizing sentiment performance.

**Acceptance Criteria:**
- [ ] Create `/lib/reports/generate.ts` with `generateReport(type: 'daily'|'weekly'|'monthly')` function
- [ ] Report content (JSON): executive summary, sentiment breakdown, top topics, top posts, comparison to previous period, AI insights
- [ ] Store in `reports` table
- [ ] Create `/app/api/cron/reports/route.ts` for scheduled generation
- [ ] Secure with `CRON_SECRET`
- [ ] Typecheck passes

### US-030: Reports listing and detail page
**Description:** As an executive user, I want to browse and read generated reports so I can review periodic brand health summaries.

**Acceptance Criteria:**
- [ ] Create `/app/reports/page.tsx` with list of reports (title, type badge, date)
- [ ] Filter by report type (daily/weekly/monthly)
- [ ] Create `/app/reports/[id]/page.tsx` detail view rendering report content sections
- [ ] Include print/export button (window.print CSS)
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-031: Response suggestions for negative posts
**Description:** As a customer service user, I want AI-suggested responses to negative posts so I can reply quickly and appropriately.

**Acceptance Criteria:**
- [ ] Create `/lib/analysis/responses.ts` with `suggestResponse(postContent: string, sentiment: string)` function
- [ ] Use Claude API to generate 2-3 response options (empathetic, informational, escalation)
- [ ] Each suggestion has a tone label and the response text
- [ ] Typecheck passes

### US-032: Response suggestions UI in post detail
**Description:** As a customer service user, I want to see and copy suggested responses when viewing a negative post so I can act fast.

**Acceptance Criteria:**
- [ ] Create post detail modal/drawer accessible from the posts feed
- [ ] Show full post content, sentiment details, topics, and platform link
- [ ] For negative posts: show "Suggested Responses" section with AI-generated options
- [ ] "Copy" button on each suggestion copies text to clipboard
- [ ] "Regenerate" button to get fresh suggestions
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-033: Platform-specific ingestion settings
**Description:** As an admin, I want to configure search terms, keywords, and enable/disable platforms so I control what's being monitored.

**Acceptance Criteria:**
- [ ] Create `/app/settings/platforms/page.tsx`
- [ ] List all platforms with toggle to enable/disable
- [ ] Per-platform configuration: search keywords (comma-separated), brand handles, hashtags
- [ ] Store configuration in `platforms` table metadata jsonb column
- [ ] Server actions for updating platform settings
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-034: User profile and notification preferences
**Description:** As a user, I want to set my role and notification preferences so the app is personalized for me.

**Acceptance Criteria:**
- [ ] Create `/app/settings/profile/page.tsx`
- [ ] Form fields: display name, role selector, email notification toggle, notification frequency
- [ ] Auto-create `user_profiles` row on first visit if not exists
- [ ] Server action to update profile
- [ ] Typecheck passes
- [ ] Verify changes work in browser

### US-035: Role-based dashboard customization
**Description:** As a user, I want my dashboard to highlight what's most relevant to my role so I'm not overwhelmed with irrelevant data.

**Acceptance Criteria:**
- [ ] Marketing role: prioritize trend charts, campaign correlation, competitor comparison
- [ ] Customer service role: prioritize recent negative posts feed, response suggestions
- [ ] Executive role: prioritize KPI cards, insights panel, report links
- [ ] Rearrange dashboard sections based on user role from `user_profiles`
- [ ] Typecheck passes
- [ ] Verify changes work in browser

## Non-Goals

- No direct posting/replying to social platforms from within the tool (copy-paste only)
- No paid social ad performance tracking (organic mentions only)
- No user-generated content moderation or takedown features
- No sentiment analysis for non-English content in v1
- No mobile native app (responsive web only)
- No real-time WebSocket streaming of posts (polling/cron-based refresh)
- No integration with CRM or ticketing systems in v1
- No white-labeling or multi-tenant support

## Technical Considerations

- **Framework:** Next.js 14+ App Router with Server Components and Server Actions
- **Database:** Supabase (PostgreSQL) with Row Level Security
- **Auth:** Supabase Auth (email/password)
- **AI:** Claude API for sentiment classification, insight generation, and response suggestions
- **Charts:** Recharts for data visualization
- **Styling:** Tailwind CSS + shadcn/ui component library
- **Cron:** Vercel Cron Jobs or external scheduler (e.g., Upstash QStash)
- **Email:** Resend for alert email notifications
- **Rate Limits:** Respect each social platform's API rate limits; implement backoff/retry
- **Environment Variables Required:**
  - `TWITTER_BEARER_TOKEN`
  - `INSTAGRAM_ACCESS_TOKEN`
  - `FACEBOOK_ACCESS_TOKEN`
  - `TIKTOK_API_KEY`
  - `REDDIT_CLIENT_ID` / `REDDIT_CLIENT_SECRET`
  - `ANTHROPIC_API_KEY` (for Claude)
  - `RESEND_API_KEY` (for email)
  - `CRON_SECRET`
