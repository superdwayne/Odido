# Odido Sense -- Technical Architecture Document

> **Version:** 1.0
> **Date:** 2026-02-10
> **Status:** Blueprint / Pre-Implementation
> **Project:** Odido Sense -- Social Brand Sentiment Tool

---

## Table of Contents

1. [System Architecture Overview](#1-system-architecture-overview)
2. [Folder Structure](#2-folder-structure)
3. [Technology Stack Decisions](#3-technology-stack-decisions)
4. [Data Flow Architecture](#4-data-flow-architecture)
5. [API Design](#5-api-design)
6. [Authentication & Authorization](#6-authentication--authorization)
7. [Cron Job Architecture](#7-cron-job-architecture)
8. [Environment & Configuration](#8-environment--configuration)
9. [Performance Considerations](#9-performance-considerations)
10. [Implementation Order](#10-implementation-order)

---

## 1. System Architecture Overview

### 1.1 High-Level System Diagram

```
+-----------------------------------------------------------------------------------+
|                              ODIDO SENSE SYSTEM                                   |
+-----------------------------------------------------------------------------------+
|                                                                                   |
|  +------------------+     +------------------+     +------------------+            |
|  |  Twitter/X API   |     |  Instagram API   |     |  Facebook API   |            |
|  +--------+---------+     +--------+---------+     +--------+---------+            |
|           |                        |                        |                      |
|  +--------+---------+     +--------+---------+                                     |
|  |  TikTok API      |     |  Reddit API      |                                    |
|  +--------+---------+     +--------+---------+                                     |
|           |                        |                                               |
|           +----------+-------------+----------+-----------+                        |
|                      |                        |                                    |
|                      v                        v                                    |
|  +-------------------+------------------------+-------------------+                |
|  |              INGESTION LAYER (Server Actions)                  |                |
|  |                                                                |                |
|  |  +------------------+  +------------------+  +--------------+  |                |
|  |  | PlatformAdapter  |  | PlatformAdapter  |  | ...adapters  |  |                |
|  |  | (twitter.ts)     |  | (instagram.ts)   |  |              |  |                |
|  |  +--------+---------+  +--------+---------+  +------+-------+  |                |
|  |           |                      |                   |          |                |
|  |           +----------+-----------+-------------------+          |                |
|  |                      |                                          |                |
|  |                      v                                          |                |
|  |           +----------+-----------+                              |                |
|  |           | Normalizer / Upsert  |                              |                |
|  |           +-----------+----------+                              |                |
|  +------------------------+----------------------------------------+                |
|                           |                                                        |
|                           v                                                        |
|  +------------------------+----------------------------------------+               |
|  |              SUPABASE (PostgreSQL + Auth + RLS)                 |               |
|  |                                                                 |               |
|  |  +----------+  +---------+  +----------+  +--------+           |               |
|  |  | posts    |  | topics  |  | sentiment|  | alerts |           |               |
|  |  +----------+  +---------+  | _scores  |  | _rules |           |               |
|  |  |platforms |  |post_    |  +----------+  +--------+           |               |
|  |  +----------+  |topics   |  |insights  |  |alert_  |           |               |
|  |  |competitors|  +---------+  +----------+  |instances          |               |
|  |  +----------+  |user_    |  |reports   |  +--------+           |               |
|  |                |profiles |  +----------+                       |               |
|  |                +---------+                                     |               |
|  +----------+----------------------------------+------------------+               |
|             |                                  |                                  |
|             v                                  v                                  |
|  +----------+-----------+     +----------------+------------------+               |
|  |   ANALYSIS LAYER     |     |   PRESENTATION LAYER              |               |
|  |                      |     |   (Next.js 15 App Router)         |               |
|  |  +-----------------+ |     |                                   |               |
|  |  | Claude API      | |     |  +-------------+  +------------+ |               |
|  |  | - Sentiment     | |     |  | Dashboard   |  | Trends     | |               |
|  |  | - Topics        | |     |  | (role-based)|  | (charts)   | |               |
|  |  | - Insights      | |     |  +-------------+  +------------+ |               |
|  |  | - Responses     | |     |  +-------------+  +------------+ |               |
|  |  +-----------------+ |     |  | Competitors |  | Alerts     | |               |
|  |                      |     |  | (benchmark) |  | (config)   | |               |
|  |  +-----------------+ |     |  +-------------+  +------------+ |               |
|  |  | Alert Evaluator | |     |  +-------------+  +------------+ |               |
|  |  +-----------------+ |     |  | Reports     |  | Settings   | |               |
|  |                      |     |  | (generated) |  | (admin)    | |               |
|  |  +-----------------+ |     |  +-------------+  +------------+ |               |
|  |  | Report Generator| |     |                                   |               |
|  |  +-----------------+ |     +-----------------------------------+               |
|  +-----------------------+                                                        |
|                                                                                   |
|  +--------------------------------------------------------------------------------+
|  |  EXTERNAL SERVICES                                                             |
|  |  +------------------+  +------------------+  +------------------+              |
|  |  | Vercel (hosting  |  | Resend (email)   |  | Claude API (AI)  |              |
|  |  | + cron jobs)     |  |                  |  |                  |              |
|  |  +------------------+  +------------------+  +------------------+              |
|  +--------------------------------------------------------------------------------+
+-----------------------------------------------------------------------------------+
```

### 1.2 Component Responsibilities

| Component | Responsibility |
|---|---|
| **Ingestion Layer** | Fetches posts from 5 social platforms via adapters, normalizes data, upserts into Supabase |
| **Analysis Layer** | Runs Claude AI for sentiment classification, topic extraction, insight generation, response suggestions |
| **Alert Engine** | Evaluates metric thresholds against rules, triggers notifications via email/webhook |
| **Report Generator** | Aggregates data over time periods, generates structured reports with AI summaries |
| **Presentation Layer** | Next.js 15 App Router pages -- dashboards, trends, competitors, alerts, reports, settings |
| **Supabase** | PostgreSQL database, auth, RLS, real-time subscriptions (future), storage |
| **Vercel** | Hosting, serverless functions, cron job scheduling |
| **Resend** | Transactional email delivery for alert notifications |
| **Claude API** | AI backbone for all NLP tasks (sentiment, topics, insights, responses) |

---

## 2. Folder Structure

```
odido-sense/
|
+-- .env.local                          # Local environment variables (git-ignored)
+-- .env.example                        # Template for required env vars
+-- .eslintrc.json                      # ESLint configuration
+-- .gitignore
+-- .prettierrc                         # Prettier configuration
+-- next.config.ts                      # Next.js 15 configuration
+-- tailwind.config.ts                  # Tailwind CSS configuration
+-- tsconfig.json                       # TypeScript configuration
+-- package.json
+-- vercel.json                         # Vercel deployment config (cron schedules)
+-- middleware.ts                        # Supabase auth middleware (route protection)
+-- components.json                     # shadcn/ui configuration
|
+-- public/
|   +-- logo.svg                        # Odido Sense logo
|   +-- favicon.ico
|   +-- icons/                          # Platform icons
|       +-- twitter.svg
|       +-- instagram.svg
|       +-- facebook.svg
|       +-- tiktok.svg
|       +-- reddit.svg
|
+-- src/
    |
    +-- app/
    |   +-- layout.tsx                  # Root layout (html, body, providers)
    |   +-- page.tsx                    # Landing/redirect to dashboard
    |   +-- loading.tsx                 # Global loading skeleton
    |   +-- error.tsx                   # Global error boundary
    |   +-- not-found.tsx              # 404 page
    |   |
    |   +-- (auth)/                     # Auth route group (no sidebar)
    |   |   +-- layout.tsx              # Auth-specific layout (centered card)
    |   |   +-- login/
    |   |   |   +-- page.tsx            # Login form
    |   |   +-- signup/
    |   |   |   +-- page.tsx            # Signup form
    |   |   +-- forgot-password/
    |   |       +-- page.tsx            # Password reset request
    |   |
    |   +-- (app)/                      # Authenticated route group (with sidebar)
    |   |   +-- layout.tsx              # App shell layout (sidebar + main)
    |   |   |
    |   |   +-- dashboard/
    |   |   |   +-- page.tsx            # Main dashboard (role-based sections)
    |   |   |   +-- loading.tsx         # Dashboard skeleton
    |   |   |
    |   |   +-- trends/
    |   |   |   +-- page.tsx            # Historical trend analysis
    |   |   |   +-- loading.tsx
    |   |   |
    |   |   +-- competitors/
    |   |   |   +-- page.tsx            # Competitor comparison
    |   |   |   +-- loading.tsx
    |   |   |
    |   |   +-- alerts/
    |   |   |   +-- page.tsx            # Alert rules + history (tabbed)
    |   |   |   +-- loading.tsx
    |   |   |
    |   |   +-- reports/
    |   |   |   +-- page.tsx            # Reports listing
    |   |   |   +-- loading.tsx
    |   |   |   +-- [id]/
    |   |   |       +-- page.tsx        # Single report detail
    |   |   |       +-- loading.tsx
    |   |   |
    |   |   +-- settings/
    |   |       +-- page.tsx            # Settings overview / redirect
    |   |       +-- profile/
    |   |       |   +-- page.tsx        # User profile + notification prefs
    |   |       +-- platforms/
    |   |       |   +-- page.tsx        # Platform ingestion settings
    |   |       +-- competitors/
    |   |           +-- page.tsx        # Competitor CRUD
    |   |
    |   +-- api/
    |       +-- cron/
    |       |   +-- ingest/
    |       |   |   +-- route.ts        # POST: Run ingestion for all platforms
    |       |   +-- analyze/
    |       |   |   +-- route.ts        # POST: Run sentiment analysis batch
    |       |   +-- alerts/
    |       |   |   +-- route.ts        # POST: Evaluate alert rules
    |       |   +-- reports/
    |       |   |   +-- route.ts        # POST: Generate scheduled reports
    |       |   +-- insights/
    |       |       +-- route.ts        # POST: Generate AI insights
    |       |
    |       +-- auth/
    |           +-- callback/
    |               +-- route.ts        # Supabase auth callback handler
    |
    +-- lib/
    |   |
    |   +-- supabase/
    |   |   +-- client.ts               # Browser Supabase client
    |   |   +-- server.ts               # Server-side Supabase client (cookies)
    |   |   +-- admin.ts                # Service-role Supabase client (for crons)
    |   |   +-- middleware.ts            # Supabase middleware helper
    |   |   +-- types.ts                # Auto-generated Database types
    |   |
    |   +-- ingestion/
    |   |   +-- types.ts                # SocialPost, PlatformAdapter interfaces
    |   |   +-- ingest.ts               # Main ingestion orchestrator (server action)
    |   |   +-- registry.ts             # Platform adapter registry
    |   |   +-- adapters/
    |   |       +-- twitter.ts          # Twitter/X API adapter
    |   |       +-- instagram.ts        # Instagram Graph API adapter
    |   |       +-- facebook.ts         # Facebook Graph API adapter
    |   |       +-- tiktok.ts           # TikTok Research API adapter
    |   |       +-- reddit.ts           # Reddit API adapter
    |   |
    |   +-- analysis/
    |   |   +-- sentiment.ts            # classifyPost(), analyzeUnprocessedPosts()
    |   |   +-- insights.ts             # generateInsights()
    |   |   +-- responses.ts            # suggestResponse()
    |   |   +-- prompts.ts              # All Claude prompt templates
    |   |
    |   +-- alerts/
    |   |   +-- evaluate.ts             # evaluateAlertRules()
    |   |   +-- notify.ts               # sendAlertNotification() (email + webhook)
    |   |
    |   +-- reports/
    |   |   +-- generate.ts             # generateReport()
    |   |
    |   +-- utils/
    |   |   +-- rate-limiter.ts         # Token bucket / sliding window rate limiter
    |   |   +-- retry.ts                # Exponential backoff retry wrapper
    |   |   +-- batch.ts                # Batch processing utility
    |   |   +-- dates.ts                # Date range helpers
    |   |   +-- errors.ts               # Structured error types
    |   |
    |   +-- constants.ts                # App-wide constants
    |   +-- config.ts                   # Runtime configuration
    |
    +-- actions/
    |   +-- dashboard.ts                # Server actions: getSummaryCards, getSentimentBreakdown
    |   +-- trends.ts                   # Server actions: getTrendData, getTopicBreakdown
    |   +-- competitors.ts              # Server actions: getComparisonData, CRUD competitors
    |   +-- alerts.ts                   # Server actions: CRUD alert rules, acknowledge alerts
    |   +-- reports.ts                  # Server actions: getReports, getReportById
    |   +-- settings.ts                 # Server actions: updateProfile, updatePlatforms
    |   +-- posts.ts                    # Server actions: getPosts, getPostById
    |   +-- auth.ts                     # Server actions: login, signup, logout
    |
    +-- components/
    |   +-- ui/                         # shadcn/ui primitives (auto-generated)
    |   |   +-- button.tsx
    |   |   +-- card.tsx
    |   |   +-- input.tsx
    |   |   +-- select.tsx
    |   |   +-- badge.tsx
    |   |   +-- dialog.tsx
    |   |   +-- dropdown-menu.tsx
    |   |   +-- tabs.tsx
    |   |   +-- table.tsx
    |   |   +-- sheet.tsx
    |   |   +-- skeleton.tsx
    |   |   +-- toast.tsx
    |   |   +-- tooltip.tsx
    |   |   +-- separator.tsx
    |   |   +-- switch.tsx
    |   |   +-- label.tsx
    |   |   +-- textarea.tsx
    |   |   +-- avatar.tsx
    |   |   +-- scroll-area.tsx
    |   |   +-- popover.tsx
    |   |   +-- calendar.tsx
    |   |   +-- command.tsx
    |   |   +-- form.tsx
    |   |   +-- chart.tsx              # shadcn/ui chart wrapper for Recharts
    |   |
    |   +-- layout/
    |   |   +-- sidebar.tsx             # Main sidebar navigation
    |   |   +-- header.tsx              # Top bar (breadcrumb, user menu)
    |   |   +-- mobile-nav.tsx          # Mobile responsive nav (Sheet-based)
    |   |   +-- user-menu.tsx           # User avatar + dropdown
    |   |   +-- role-badge.tsx          # Role indicator component
    |   |
    |   +-- dashboard/
    |   |   +-- summary-cards.tsx       # KPI summary cards
    |   |   +-- sentiment-pie-chart.tsx # Donut chart for sentiment split
    |   |   +-- recent-posts-feed.tsx   # Scrollable posts list
    |   |   +-- insights-panel.tsx      # AI insights collapsible section
    |   |   +-- time-range-selector.tsx # 24h / 7d / 30d toggle
    |   |   +-- post-card.tsx           # Individual post display card
    |   |   +-- post-detail-drawer.tsx  # Drawer/modal for post detail + responses
    |   |
    |   +-- trends/
    |   |   +-- sentiment-line-chart.tsx  # Line chart: sentiment over time
    |   |   +-- topic-bar-chart.tsx       # Top topics bar chart
    |   |   +-- date-range-picker.tsx     # Date range picker
    |   |   +-- group-by-toggle.tsx       # Day/week/month toggle
    |   |
    |   +-- competitors/
    |   |   +-- comparison-chart.tsx      # Grouped bar chart
    |   |   +-- competitor-card.tsx       # Individual competitor summary
    |   |
    |   +-- alerts/
    |   |   +-- rule-form.tsx             # Create/edit alert rule form
    |   |   +-- rule-list.tsx             # Alert rules table
    |   |   +-- alert-history.tsx         # Triggered alerts list
    |   |   +-- alert-status-badge.tsx    # active/acknowledged/resolved badge
    |   |
    |   +-- reports/
    |   |   +-- report-list.tsx           # Reports table with filters
    |   |   +-- report-detail.tsx         # Rendered report sections
    |   |   +-- report-type-badge.tsx     # daily/weekly/monthly badge
    |   |
    |   +-- settings/
    |   |   +-- profile-form.tsx          # User profile edit form
    |   |   +-- platform-list.tsx         # Platform toggle + config
    |   |   +-- competitor-form.tsx       # Add/edit competitor form
    |   |   +-- competitor-list.tsx       # Competitors management table
    |   |
    |   +-- shared/
    |       +-- sentiment-badge.tsx       # Colored sentiment indicator
    |       +-- platform-icon.tsx         # Platform icon renderer
    |       +-- loading-skeleton.tsx      # Reusable skeleton patterns
    |       +-- empty-state.tsx           # Empty state illustrations
    |       +-- error-state.tsx           # Error boundary fallback
    |       +-- data-table.tsx            # Generic sortable/filterable table
    |       +-- confirm-dialog.tsx        # Confirmation modal
    |
    +-- hooks/
    |   +-- use-user.ts                   # Current user + profile hook
    |   +-- use-time-range.ts             # Time range state management
    |   +-- use-debounce.ts               # Input debounce hook
    |
    +-- types/
    |   +-- database.ts                   # Re-export of generated Supabase types
    |   +-- domain.ts                     # Domain-specific types (SentimentType, Role, etc.)
    |   +-- api.ts                        # API response types
    |
    +-- styles/
        +-- globals.css                   # Tailwind directives + CSS variables

+-- supabase/
    +-- config.toml                       # Supabase local dev config
    +-- seed.sql                          # Seed data (platforms, test data)
    +-- migrations/
        +-- 001_platforms_and_posts.sql   # US-001: platforms, posts tables
        +-- 002_sentiment_and_topics.sql  # US-002: sentiment_scores, topics, post_topics
        +-- 003_competitors.sql           # US-003: competitors, posts.competitor_id
        +-- 004_alerts.sql                # US-004: alert_rules, alert_instances
        +-- 005_reports_insights.sql      # US-005: reports, insights
        +-- 006_user_profiles.sql         # US-006: user_profiles + RLS policies
```

---

## 3. Technology Stack Decisions

### 3.1 Framework: Next.js 15 App Router

**Decision:** Next.js 15 with App Router, React Server Components, and Server Actions.

**Why:**
- **Server Components** reduce client bundle size by keeping data-fetching and heavy logic on the server. Dashboards with charts and data tables benefit enormously because most of the page can be rendered server-side.
- **Server Actions** eliminate the need for separate API routes for mutations. CRUD operations on alert rules, competitors, and user profiles become simple async functions colocated with their forms.
- **Streaming and Suspense** allow progressive loading of dashboard sections. The summary cards can render before the heavier charts complete.
- **Built-in caching** with `unstable_cache` / `revalidatePath` / `revalidateTag` gives fine-grained control over how often sentiment data refreshes.
- **Vercel deployment** is zero-config, with native cron job support for scheduled ingestion.

**Alternatives considered:**
- **Remix**: Strong data loading patterns but smaller ecosystem. No built-in cron support on Vercel.
- **SvelteKit**: Excellent performance but the team has more React experience. shadcn/ui and Recharts are React-native.
- **Astro + React islands**: Great for static-heavy sites but Odido Sense is a dynamic dashboard app.

### 3.2 Database: Supabase (PostgreSQL)

**Decision:** Supabase as the managed PostgreSQL backend with built-in auth.

**Why:**
- **PostgreSQL** provides JSONB columns (for flexible platform metadata, report content), advanced indexing (GIN indexes on JSONB, partial indexes on sentiment), and window functions for trend aggregation.
- **Row Level Security (RLS)** enforces data access at the database level. Even if application code has a bug, users cannot read other users' profiles or modify alert rules they do not own.
- **Supabase Auth** integrates seamlessly -- no separate auth service to maintain. Email/password is sufficient for an internal tool.
- **Generated TypeScript types** via `supabase gen types` ensure type safety from database to UI with zero drift.
- **Supabase client libraries** handle connection pooling, realtime subscriptions (future), and storage (for competitor logos).
- **Free tier** is generous for development; Pro tier scales well for production.

**Alternatives considered:**
- **PlanetScale (MySQL)**: No native JSONB, no built-in auth. Would require a separate auth provider.
- **Neon (PostgreSQL)**: Good PostgreSQL alternative but lacks the integrated auth and auto-generated types of Supabase.
- **Firebase**: NoSQL model is a poor fit for the relational nature of posts/sentiment/topics with complex joins and aggregations.

### 3.3 AI: Claude API (Anthropic)

**Decision:** Anthropic Claude API (`claude-sonnet-4-20250514`) for all NLP tasks.

**Why:**
- **Superior instruction following** for structured JSON output. Sentiment classification requires reliable JSON responses with exact fields -- Claude excels at this.
- **Large context window** (200K tokens) allows batching multiple posts into a single API call for efficient classification, reducing cost and latency.
- **Nuanced understanding** of brand sentiment, sarcasm, and Dutch/English code-switching that is common in Netherlands-market social media.
- **Safety and reliability** -- Claude is less likely to hallucinate sentiment scores or produce toxic response suggestions.
- **Cost-effective** for batch processing -- Sonnet tier provides the right balance of quality and cost.

**Model usage by task:**
| Task | Model | Reason |
|---|---|---|
| Sentiment classification | `claude-sonnet-4-20250514` | High volume, needs good quality at lower cost |
| Topic extraction | `claude-sonnet-4-20250514` | Bundled with sentiment in same call |
| Insight generation | `claude-sonnet-4-20250514` | Needs stronger reasoning for actionable insights |
| Response suggestions | `claude-sonnet-4-20250514` | Needs nuanced tone for customer-facing text |

**Alternatives considered:**
- **OpenAI GPT-4o**: Comparable quality but higher cost per token. Claude's structured output is more reliable for our JSON-heavy pipeline.
- **Open-source (Llama 3, Mistral)**: Would require self-hosting infrastructure and GPU management. Operational overhead not justified for an internal tool.
- **Pre-trained sentiment models (VADER, TextBlob)**: Too simplistic. Cannot handle sarcasm, multi-topic extraction, or generate insights/responses.

### 3.4 Charts: Recharts

**Decision:** Recharts for all data visualization.

**Why:**
- **React-native** composable API -- charts are JSX components that fit naturally into Next.js.
- **shadcn/ui has a Chart component** built on Recharts, providing pre-styled chart containers with consistent theming.
- **Responsive** out of the box with `<ResponsiveContainer>`.
- **Sufficient chart types**: PieChart (sentiment split), LineChart (trends), BarChart (topics, competitor comparison) cover all dashboard needs.
- **Lightweight** compared to D3-based alternatives.

**Alternatives considered:**
- **Chart.js**: Canvas-based, harder to style consistently with Tailwind. Not as composable in React.
- **Nivo**: Beautiful but heavier. More features than we need.
- **Tremor**: Built for dashboards but opinionated about styling. Conflicts with shadcn/ui design system.

### 3.5 UI Components: shadcn/ui + Tailwind CSS

**Decision:** shadcn/ui as the component system, Tailwind CSS for styling.

**Why:**
- **Copy-paste model** means components live in our codebase (`src/components/ui/`), fully customizable. No vendor lock-in to a npm package.
- **Accessible by default** -- built on Radix UI primitives with proper ARIA attributes.
- **Consistent design** with minimal effort. Cards, tables, forms, dialogs, badges all share the same design language.
- **Tailwind CSS** enables rapid prototyping with utility classes. The `cn()` helper from shadcn/ui makes conditional classes clean.
- **Dark mode ready** via CSS variables and Tailwind's dark mode support.

**Alternatives considered:**
- **Material UI**: Heavy bundle size, opinionated design that does not match Odido's brand.
- **Chakra UI**: Good accessibility but runtime CSS-in-JS has performance implications with Server Components.
- **Ant Design**: Enterprise-focused but very opinionated. Difficult to customize to match Odido's brand.

### 3.6 Email: Resend

**Decision:** Resend for transactional alert notification emails.

**Why:**
- **Developer-friendly** API with first-class Next.js support.
- **React Email** integration lets us build email templates as React components, sharing types and components with the main app.
- **Generous free tier** (100 emails/day) is sufficient for alert notifications.
- **Excellent deliverability** for transactional email.

**Alternatives considered:**
- **SendGrid**: More complex setup, heavier SDK. Overkill for our notification-only use case.
- **AWS SES**: Cheapest at scale but requires AWS account management and DNS setup.
- **Nodemailer + SMTP**: Self-managed, harder to monitor deliverability.

### 3.7 Cron Scheduling: Vercel Cron Jobs

**Decision:** Vercel Cron Jobs as the primary scheduler, with Upstash QStash as a fallback.

**Why:**
- **Zero infrastructure** -- cron schedules are defined in `vercel.json` and execute as serverless function invocations.
- **Native integration** with the deployment platform. No separate scheduler to manage.
- **CRON_SECRET** verification ensures only Vercel can trigger the endpoints.
- **Upstash QStash** as a fallback provides: guaranteed delivery with retries, longer execution times via callbacks, and dead letter queues.

**Alternatives considered:**
- **GitHub Actions scheduled workflows**: Awkward for application cron jobs. Would need to call API endpoints externally.
- **AWS EventBridge + Lambda**: Requires separate AWS infrastructure. Unnecessary when Vercel provides native cron.
- **node-cron in a long-running process**: Not compatible with serverless architecture.

---

## 4. Data Flow Architecture

### 4.1 Ingestion Flow

```
[Cron Trigger: every 15 min]
         |
         v
/api/cron/ingest/route.ts
         |
         +-- Verify CRON_SECRET header
         |
         v
ingest.ts: runIngestionForAllPlatforms()
         |
         +-- Query `platforms` table for enabled platforms
         |
         v
    For each enabled platform (parallel with concurrency limit = 3):
         |
         +-- registry.ts: getAdapter(platform.slug)
         |       |
         |       +-- Returns appropriate PlatformAdapter
         |
         +-- adapter.fetchPosts(config)
         |       |
         |       +-- Call social API with keywords from platform.metadata
         |       +-- Handle pagination (fetch up to N pages)
         |       +-- Apply rate limiter (token bucket per platform)
         |       +-- Retry on 429/5xx with exponential backoff
         |
         +-- adapter.normalizePosts(rawData)
         |       |
         |       +-- Map platform-specific fields to SocialPost interface
         |       +-- Extract author_handle, content, media_url, post_url, posted_at
         |       +-- Tag with competitor_id if content matches competitor keywords
         |
         +-- ingest.ts: upsertPosts(normalizedPosts)
                |
                +-- Supabase upsert with ON CONFLICT (platform_id, external_id) DO UPDATE
                +-- Return { inserted: N, updated: M, errors: E }
         |
         v
    Return aggregated ingestion summary as JSON response
```

### 4.2 Analysis Flow

```
[Cron Trigger: every 15 min, offset by 5 min from ingestion]
         |
         v
/api/cron/analyze/route.ts
         |
         +-- Verify CRON_SECRET header
         |
         v
sentiment.ts: analyzeUnprocessedPosts()
         |
         +-- Query posts LEFT JOIN sentiment_scores WHERE sentiment_scores.id IS NULL
         +-- Limit to batch size (50 posts per run)
         |
         v
    For each batch of 10 posts:
         |
         +-- sentiment.ts: classifyBatch(posts)
         |       |
         |       +-- Build Claude prompt with all 10 posts
         |       +-- Request structured JSON output:
         |       |     {
         |       |       "results": [
         |       |         {
         |       |           "post_index": 0,
         |       |           "sentiment": "positive" | "neutral" | "negative",
         |       |           "confidence": 0.0-1.0,
         |       |           "topics": ["network_quality", "pricing", ...]
         |       |         }
         |       |       ]
         |       |     }
         |       |
         |       +-- Parse and validate response against Zod schema
         |       +-- Retry on parse failure (up to 2 retries)
         |
         +-- For each result:
         |       +-- Insert into sentiment_scores (post_id, sentiment, confidence, model_version)
         |       +-- Upsert topics into topics table (ON CONFLICT name DO NOTHING)
         |       +-- Insert into post_topics join table
         |
         v
    Return { processed: N, errors: E }
```

### 4.3 Alert Evaluation Flow

```
[Cron Trigger: every 5 min]
         |
         v
/api/cron/alerts/route.ts
         |
         +-- Verify CRON_SECRET header
         |
         v
evaluate.ts: evaluateAlertRules()
         |
         +-- Query all enabled alert_rules
         |
         v
    For each rule:
         |
         +-- Compute current metric value:
         |       |
         |       +-- "negative_pct": COUNT(negative) / COUNT(*) in window
         |       +-- "positive_pct": COUNT(positive) / COUNT(*) in window
         |       +-- "volume_spike": COUNT(*) in window vs previous window
         |       +-- "avg_confidence": AVG(confidence) in window
         |
         +-- Compare metric_value against rule.threshold with rule.comparison
         |
         +-- If threshold breached:
         |       |
         |       +-- Check for existing unresolved alert_instance for this rule
         |       |   (prevent duplicate alerts within cooldown period)
         |       |
         |       +-- If no recent instance: INSERT into alert_instances
         |       |
         |       +-- notify.ts: sendAlertNotification(instance, rule)
         |               |
         |               +-- If rule.notify_email: send via Resend
         |               +-- If rule.notify_webhook: POST JSON to webhook URL
         |
         +-- If threshold NOT breached AND open instance exists:
                 +-- Set resolved_at = NOW() on the instance
```

### 4.4 Insight Generation Flow

```
[Cron Trigger: daily at 06:00 UTC]
         |
         v
/api/cron/insights/route.ts
         |
         v
insights.ts: generateInsights(periodStart, periodEnd)
         |
         +-- Aggregate data for the period:
         |       +-- Total post volume and sentiment breakdown
         |       +-- Top topics and their sentiment distribution
         |       +-- Comparison to previous period (delta)
         |       +-- Alert frequency and types
         |       +-- Competitor sentiment comparison
         |
         +-- Build Claude prompt with aggregated data
         |       +-- Request 3-5 actionable insights as structured JSON
         |       +-- Each insight: { content, category, severity }
         |
         +-- Parse response, validate with Zod
         |
         +-- Insert insights into `insights` table
         |
         v
    Return { generated: N }
```

### 4.5 Report Generation Flow

```
[Cron Trigger: daily 07:00 UTC / weekly Monday 07:00 / monthly 1st 07:00]
         |
         v
/api/cron/reports/route.ts
         |
         v
generate.ts: generateReport(type)
         |
         +-- Determine period_start and period_end based on type
         |
         +-- Aggregate data:
         |       +-- Executive summary metrics
         |       +-- Sentiment breakdown (overall + per platform)
         |       +-- Top 10 topics with sentiment
         |       +-- Top 10 posts (most engagement / strongest sentiment)
         |       +-- Comparison to previous period
         |       +-- Fetch associated insights from the period
         |
         +-- Build Claude prompt for executive summary text
         |
         +-- Construct report content JSON:
         |       {
         |         "executive_summary": "...",
         |         "metrics": { ... },
         |         "sentiment_breakdown": { ... },
         |         "top_topics": [...],
         |         "top_posts": [...],
         |         "period_comparison": { ... },
         |         "insights": [...],
         |         "recommendations": [...]
         |       }
         |
         +-- Insert into `reports` table
         |
         v
    Return { report_id: "..." }
```

### 4.6 Dashboard Data Flow (Read Path)

```
Browser Request -> Next.js Server Component
         |
         v
    Server Component (e.g., dashboard/page.tsx)
         |
         +-- Parallel data fetching with Promise.all():
         |       |
         |       +-- actions/dashboard.ts: getSummaryCards(timeRange)
         |       +-- actions/dashboard.ts: getSentimentBreakdown(timeRange)
         |       +-- actions/dashboard.ts: getRecentPosts(filters)
         |       +-- actions/dashboard.ts: getLatestInsights()
         |
         +-- Each server action:
         |       +-- createServerClient() -> Supabase client with user context
         |       +-- RLS enforces access control automatically
         |       +-- Query with optimized SQL (indexed columns, limited fields)
         |       +-- Return typed data
         |
         v
    Server Component renders HTML with data
         |
         +-- Interactive sections use Client Components:
         |       +-- <SentimentPieChart data={breakdown} />  (client: Recharts)
         |       +-- <TimeRangeSelector />                   (client: state)
         |       +-- <PostDetailDrawer />                    (client: dialog)
         |
         v
    Streamed HTML to browser (Suspense boundaries for progressive loading)
```

---

## 5. API Design

### 5.1 Cron API Routes

All cron routes are `POST` endpoints secured with `CRON_SECRET` header verification.

#### `POST /api/cron/ingest`

Triggers ingestion for all enabled platforms.

```typescript
// src/app/api/cron/ingest/route.ts

import { NextRequest, NextResponse } from "next/server";
import { runIngestionForAllPlatforms } from "@/lib/ingestion/ingest";

export const maxDuration = 300; // 5 minutes (Vercel Pro)

export async function POST(request: NextRequest): Promise<NextResponse> {
  // Verify cron secret
  const authHeader = request.headers.get("authorization");
  if (authHeader !== `Bearer ${process.env.CRON_SECRET}`) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const result = await runIngestionForAllPlatforms();
  return NextResponse.json(result);
}

// Response type:
type IngestionResult = {
  success: boolean;
  platforms: {
    slug: string;
    inserted: number;
    updated: number;
    errors: string[];
  }[];
  duration_ms: number;
};
```

#### `POST /api/cron/analyze`

Runs sentiment analysis on unprocessed posts.

```typescript
// src/app/api/cron/analyze/route.ts

export const maxDuration = 300;

export async function POST(request: NextRequest): Promise<NextResponse> {
  // Verify CRON_SECRET (same pattern)
  const result = await analyzeUnprocessedPosts({ batchSize: 50 });
  return NextResponse.json(result);
}

// Response type:
type AnalysisResult = {
  success: boolean;
  processed: number;
  failed: number;
  errors: string[];
  duration_ms: number;
};
```

#### `POST /api/cron/alerts`

Evaluates all alert rules.

```typescript
// src/app/api/cron/alerts/route.ts

export const maxDuration = 60;

export async function POST(request: NextRequest): Promise<NextResponse> {
  const result = await evaluateAlertRules();
  return NextResponse.json(result);
}

// Response type:
type AlertEvaluationResult = {
  success: boolean;
  rules_evaluated: number;
  alerts_triggered: number;
  alerts_resolved: number;
  notifications_sent: number;
};
```

#### `POST /api/cron/insights`

Generates AI insights for the previous day.

```typescript
// src/app/api/cron/insights/route.ts

export const maxDuration = 120;

export async function POST(request: NextRequest): Promise<NextResponse> {
  const yesterday = getYesterday();
  const result = await generateInsights(yesterday.start, yesterday.end);
  return NextResponse.json(result);
}
```

#### `POST /api/cron/reports`

Generates scheduled reports. Accepts `type` query parameter.

```typescript
// src/app/api/cron/reports/route.ts

export const maxDuration = 180;

export async function POST(request: NextRequest): Promise<NextResponse> {
  const { searchParams } = new URL(request.url);
  const type = searchParams.get("type") as "daily" | "weekly" | "monthly";
  const result = await generateReport(type);
  return NextResponse.json(result);
}
```

### 5.2 Auth API Route

#### `GET /api/auth/callback`

Handles Supabase OAuth callback (code exchange).

```typescript
// src/app/api/auth/callback/route.ts

import { NextRequest, NextResponse } from "next/server";
import { createServerClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest): Promise<NextResponse> {
  const { searchParams } = new URL(request.url);
  const code = searchParams.get("code");
  const next = searchParams.get("next") ?? "/dashboard";

  if (code) {
    const supabase = await createServerClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) {
      return NextResponse.redirect(new URL(next, request.url));
    }
  }

  return NextResponse.redirect(new URL("/login?error=auth_failed", request.url));
}
```

### 5.3 Server Actions

All server actions use Supabase server client with user context (RLS-enforced).

#### Dashboard Actions (`src/actions/dashboard.ts`)

```typescript
"use server";

import { createServerClient } from "@/lib/supabase/server";
import { TimeRange } from "@/types/domain";

// ---- Summary Cards ----
export async function getSummaryCards(timeRange: TimeRange): Promise<SummaryCards> {
  const supabase = await createServerClient();
  const since = getDateFromRange(timeRange);

  // Total posts in range
  const { count: totalPosts } = await supabase
    .from("posts")
    .select("*", { count: "exact", head: true })
    .gte("posted_at", since.toISOString());

  // Sentiment split
  const { data: sentimentCounts } = await supabase
    .rpc("get_sentiment_counts", { since_date: since.toISOString() });

  // Average confidence
  const { data: avgConfidence } = await supabase
    .rpc("get_avg_confidence", { since_date: since.toISOString() });

  // Most active platform
  const { data: platformCounts } = await supabase
    .rpc("get_platform_post_counts", { since_date: since.toISOString() });

  return {
    totalPosts: totalPosts ?? 0,
    sentimentSplit: parseSentimentCounts(sentimentCounts),
    avgConfidence: avgConfidence?.[0]?.avg ?? 0,
    mostActivePlatform: platformCounts?.[0]?.name ?? "N/A",
  };
}

type SummaryCards = {
  totalPosts: number;
  sentimentSplit: { positive: number; neutral: number; negative: number };
  avgConfidence: number;
  mostActivePlatform: string;
};

// ---- Sentiment Breakdown (for pie chart) ----
export async function getSentimentBreakdown(
  timeRange: TimeRange
): Promise<SentimentBreakdown[]> { ... }

// ---- Recent Posts (for feed) ----
export async function getRecentPosts(params: {
  limit?: number;
  sentiment?: SentimentType | "all";
  offset?: number;
}): Promise<PostWithSentiment[]> { ... }

// ---- Latest Insights ----
export async function getLatestInsights(
  limit?: number
): Promise<Insight[]> { ... }
```

#### Trend Actions (`src/actions/trends.ts`)

```typescript
"use server";

export async function getTrendData(params: {
  startDate: string;      // ISO date
  endDate: string;        // ISO date
  groupBy: "day" | "week" | "month";
  topicSlug?: string;     // Optional topic filter
}): Promise<TrendDataPoint[]> { ... }

type TrendDataPoint = {
  period: string;         // "2026-02-01", "2026-W05", "2026-02"
  positive: number;
  neutral: number;
  negative: number;
  total: number;
};

export async function getTopicBreakdown(params: {
  startDate: string;
  endDate: string;
  limit?: number;
}): Promise<TopicBreakdown[]> { ... }

type TopicBreakdown = {
  topic: string;
  slug: string;
  total: number;
  positive: number;
  neutral: number;
  negative: number;
};
```

#### Competitor Actions (`src/actions/competitors.ts`)

```typescript
"use server";

export async function getComparisonData(params: {
  startDate: string;
  endDate: string;
}): Promise<CompetitorComparison[]> { ... }

type CompetitorComparison = {
  name: string;           // "Odido" | competitor name
  positive_pct: number;
  neutral_pct: number;
  negative_pct: number;
  total_posts: number;
};

export async function getCompetitors(): Promise<Competitor[]> { ... }

export async function createCompetitor(data: {
  name: string;
  keywords: string[];
  logo_url?: string;
}): Promise<{ id: string }> { ... }

export async function updateCompetitor(
  id: string,
  data: Partial<CompetitorInput>
): Promise<void> { ... }

export async function deleteCompetitor(id: string): Promise<void> { ... }
```

#### Alert Actions (`src/actions/alerts.ts`)

```typescript
"use server";

export async function getAlertRules(): Promise<AlertRule[]> { ... }

export async function createAlertRule(data: {
  name: string;
  metric: AlertMetric;
  threshold: number;
  comparison: "gt" | "lt" | "eq";
  window_minutes: number;
  notify_email?: string;
  notify_webhook?: string;
}): Promise<{ id: string }> { ... }

export async function updateAlertRule(
  id: string,
  data: Partial<AlertRuleInput>
): Promise<void> { ... }

export async function deleteAlertRule(id: string): Promise<void> { ... }

export async function toggleAlertRule(
  id: string,
  enabled: boolean
): Promise<void> { ... }

export async function getAlertHistory(params: {
  status?: "active" | "acknowledged" | "resolved";
  limit?: number;
  offset?: number;
}): Promise<AlertInstance[]> { ... }

export async function acknowledgeAlert(instanceId: string): Promise<void> { ... }
```

#### Report Actions (`src/actions/reports.ts`)

```typescript
"use server";

export async function getReports(params: {
  type?: ReportType;
  limit?: number;
  offset?: number;
}): Promise<ReportSummary[]> { ... }

export async function getReportById(id: string): Promise<ReportDetail> { ... }
```

#### Post Actions (`src/actions/posts.ts`)

```typescript
"use server";

export async function getPostById(
  id: string
): Promise<PostDetail | null> { ... }

export async function getResponseSuggestions(
  postId: string
): Promise<ResponseSuggestion[]> { ... }

type ResponseSuggestion = {
  tone: "empathetic" | "informational" | "escalation";
  text: string;
};
```

#### Settings Actions (`src/actions/settings.ts`)

```typescript
"use server";

export async function getUserProfile(): Promise<UserProfile | null> { ... }

export async function updateUserProfile(data: {
  display_name?: string;
  role?: UserRole;
  notification_preferences?: NotificationPreferences;
}): Promise<void> { ... }

export async function ensureUserProfile(): Promise<UserProfile> { ... }
// Auto-creates profile if not exists (called on first app load)

export async function getPlatforms(): Promise<Platform[]> { ... }

export async function updatePlatformSettings(
  platformId: string,
  data: { enabled?: boolean; metadata?: PlatformMetadata }
): Promise<void> { ... }
```

#### Auth Actions (`src/actions/auth.ts`)

```typescript
"use server";

import { redirect } from "next/navigation";
import { createServerClient } from "@/lib/supabase/server";

export async function login(formData: FormData): Promise<{ error?: string }> {
  const supabase = await createServerClient();
  const { error } = await supabase.auth.signInWithPassword({
    email: formData.get("email") as string,
    password: formData.get("password") as string,
  });

  if (error) return { error: error.message };
  redirect("/dashboard");
}

export async function signup(formData: FormData): Promise<{ error?: string }> {
  const supabase = await createServerClient();
  const { error } = await supabase.auth.signUp({
    email: formData.get("email") as string,
    password: formData.get("password") as string,
  });

  if (error) return { error: error.message };
  redirect("/login?message=Check your email to confirm your account");
}

export async function logout(): Promise<void> {
  const supabase = await createServerClient();
  await supabase.auth.signOut();
  redirect("/login");
}
```

---

## 6. Authentication & Authorization

### 6.1 Auth Flow

```
1. User visits any (app)/* route
         |
         v
2. middleware.ts intercepts request
         |
         +-- Creates Supabase server client from cookies
         +-- Calls supabase.auth.getUser()
         |
         +-- If no session:
         |       +-- Redirect to /login
         |
         +-- If session valid:
                 +-- Continue to requested route
                 +-- User context available in server components/actions

3. Login Flow:
   /login page -> login() server action -> supabase.auth.signInWithPassword()
         |
         +-- Success: redirect to /dashboard
         +-- Failure: return error message to form

4. Signup Flow:
   /signup page -> signup() server action -> supabase.auth.signUp()
         |
         +-- Sends confirmation email
         +-- User confirms -> /api/auth/callback exchanges code for session
```

### 6.2 Middleware Implementation

```typescript
// middleware.ts (project root / src root)

import { type NextRequest, NextResponse } from "next/server";
import { updateSession } from "@/lib/supabase/middleware";

export async function middleware(request: NextRequest) {
  return await updateSession(request);
}

export const config = {
  matcher: [
    // Match all routes except static files, api/cron (secured differently), and auth pages
    "/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$|api/cron).*)",
  ],
};
```

```typescript
// src/lib/supabase/middleware.ts

import { createServerClient } from "@supabase/ssr";
import { type NextRequest, NextResponse } from "next/server";

export async function updateSession(request: NextRequest) {
  let supabaseResponse = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() { return request.cookies.getAll(); },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) =>
            request.cookies.set(name, value)
          );
          supabaseResponse = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            supabaseResponse.cookies.set(name, value, options)
          );
        },
      },
    }
  );

  const { data: { user } } = await supabase.auth.getUser();

  const isAuthRoute = request.nextUrl.pathname.startsWith("/login") ||
                      request.nextUrl.pathname.startsWith("/signup") ||
                      request.nextUrl.pathname.startsWith("/forgot-password");

  if (!user && !isAuthRoute) {
    const url = request.nextUrl.clone();
    url.pathname = "/login";
    return NextResponse.redirect(url);
  }

  if (user && isAuthRoute) {
    const url = request.nextUrl.clone();
    url.pathname = "/dashboard";
    return NextResponse.redirect(url);
  }

  return supabaseResponse;
}
```

### 6.3 Row Level Security (RLS) Policies

```sql
-- =============================================
-- user_profiles: Users can read/update their own, admins can read all
-- =============================================

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

-- Users can read their own profile
CREATE POLICY "Users can read own profile"
  ON user_profiles FOR SELECT
  USING (auth.uid() = user_id);

-- Admins can read all profiles
CREATE POLICY "Admins can read all profiles"
  ON user_profiles FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_id = auth.uid() AND role = 'admin'
    )
  );

-- Users can update their own profile
CREATE POLICY "Users can update own profile"
  ON user_profiles FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Users can insert their own profile (first-time setup)
CREATE POLICY "Users can insert own profile"
  ON user_profiles FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- =============================================
-- posts, sentiment_scores, topics, post_topics: Readable by all authenticated users
-- =============================================

ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE sentiment_scores ENABLE ROW LEVEL SECURITY;
ALTER TABLE topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE post_topics ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read posts"
  ON posts FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can read sentiment_scores"
  ON sentiment_scores FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can read topics"
  ON topics FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can read post_topics"
  ON post_topics FOR SELECT
  USING (auth.role() = 'authenticated');

-- NOTE: INSERT/UPDATE on posts, sentiment_scores, topics, post_topics is done
-- via the service-role client (admin.ts) in cron jobs. No user-facing write
-- policies are needed for these tables.

-- =============================================
-- alert_rules: All authenticated users can read; admins can CRUD
-- =============================================

ALTER TABLE alert_rules ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read alert_rules"
  ON alert_rules FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Admins can manage alert_rules"
  ON alert_rules FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- alert_instances: Readable by all, acknowledgment by any authenticated user
-- =============================================

ALTER TABLE alert_instances ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read alert_instances"
  ON alert_instances FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can acknowledge alerts"
  ON alert_instances FOR UPDATE
  USING (auth.role() = 'authenticated')
  WITH CHECK (auth.role() = 'authenticated');

-- =============================================
-- competitors: Readable by all, CRUD by admins
-- =============================================

ALTER TABLE competitors ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read competitors"
  ON competitors FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Admins can manage competitors"
  ON competitors FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- platforms: Readable by all, update by admins
-- =============================================

ALTER TABLE platforms ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read platforms"
  ON platforms FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Admins can update platforms"
  ON platforms FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- reports, insights: Readable by all authenticated users
-- =============================================

ALTER TABLE reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE insights ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read reports"
  ON reports FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can read insights"
  ON insights FOR SELECT
  USING (auth.role() = 'authenticated');
```

### 6.4 Supabase Client Strategy

Three client types for different contexts:

```typescript
// src/lib/supabase/client.ts -- Browser client (Client Components)
import { createBrowserClient } from "@supabase/ssr";
import type { Database } from "./types";

export function createClient() {
  return createBrowserClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  );
}

// src/lib/supabase/server.ts -- Server client (Server Components, Server Actions)
import { createServerClient as createSSRServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import type { Database } from "./types";

export async function createServerClient() {
  const cookieStore = await cookies();
  return createSSRServerClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() { return cookieStore.getAll(); },
        setAll(cookiesToSet) {
          try {
            cookiesToSet.forEach(({ name, value, options }) =>
              cookieStore.set(name, value, options)
            );
          } catch {
            // The `setAll` method was called from a Server Component.
            // This can be ignored if you have middleware refreshing sessions.
          }
        },
      },
    }
  );
}

// src/lib/supabase/admin.ts -- Service-role client (Cron jobs, background tasks)
import { createClient } from "@supabase/supabase-js";
import type { Database } from "./types";

export function createAdminClient() {
  return createClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    }
  );
}
// WARNING: This client bypasses RLS. Only use in cron routes and background jobs.
```

### 6.5 Role-Based Access Matrix

| Resource | Marketing | Customer Service | Executive | Admin |
|---|---|---|---|---|
| Dashboard (read) | Full | Full | Full | Full |
| Posts feed (read) | Full | Full | Full | Full |
| Trends (read) | Full | Full | Full | Full |
| Competitor data (read) | Full | Full | Full | Full |
| Competitor CRUD | -- | -- | -- | Full |
| Alert rules (read) | Full | Full | Full | Full |
| Alert rules CRUD | -- | -- | -- | Full |
| Alert acknowledge | Full | Full | Full | Full |
| Reports (read) | Full | Full | Full | Full |
| Response suggestions | Full | Full | -- | Full |
| Platform settings | -- | -- | -- | Full |
| User profile (own) | CRUD | CRUD | CRUD | CRUD |
| User profiles (all) | -- | -- | -- | Read |

Role enforcement is done at two levels:
1. **Database level**: RLS policies (admin checks for CRUD operations)
2. **UI level**: Conditional rendering of admin-only sections (settings pages show read-only or redirect for non-admins)

---

## 7. Cron Job Architecture

### 7.1 Schedule Configuration

```json
// vercel.json
{
  "crons": [
    {
      "path": "/api/cron/ingest",
      "schedule": "*/15 * * * *"
    },
    {
      "path": "/api/cron/analyze",
      "schedule": "5,20,35,50 * * * *"
    },
    {
      "path": "/api/cron/alerts",
      "schedule": "*/5 * * * *"
    },
    {
      "path": "/api/cron/insights",
      "schedule": "0 6 * * *"
    },
    {
      "path": "/api/cron/reports?type=daily",
      "schedule": "0 7 * * *"
    },
    {
      "path": "/api/cron/reports?type=weekly",
      "schedule": "0 7 * * 1"
    },
    {
      "path": "/api/cron/reports?type=monthly",
      "schedule": "0 7 1 * *"
    }
  ]
}
```

### 7.2 Schedule Timeline (UTC)

```
Every 5 min:    |--alerts--|--alerts--|--alerts--|--alerts--|--alerts--|--alerts--|
                00         05         10         15         20         25         30

Every 15 min:   |----ingest----|                 |----ingest----|
                00              ~05              15              ~20

Offset 5 min:             |----analyze----|                 |----analyze----|
                          05               ~10              20               ~25

Daily:                                              06:00 insights
                                                    07:00 daily report

Weekly (Mon):                                       07:00 weekly report
Monthly (1st):                                      07:00 monthly report
```

### 7.3 Job Dependencies

```
                    +------------------+
                    |   INGEST         |
                    |  (every 15 min)  |
                    +--------+---------+
                             |
                             | new posts in DB
                             v
                    +--------+---------+
                    |   ANALYZE        |
                    |  (offset 5 min)  |
                    +--------+---------+
                             |
                             | sentiment + topics in DB
                             v
              +--------------+--------------+
              |                             |
    +---------+---------+         +---------+---------+
    |   ALERT EVAL      |         |   INSIGHTS        |
    |  (every 5 min)    |         |  (daily 06:00)    |
    +---------+---------+         +---------+---------+
              |                             |
              v                             v
    +---------+---------+         +---------+---------+
    |   NOTIFICATIONS   |         |   REPORTS          |
    |  (inline)         |         |  (daily 07:00)     |
    +-------------------+         +--------------------+
```

Key dependency rules:
- **Analyze** must run after **Ingest** to have posts to process. The 5-minute offset ensures ingested posts are committed before analysis begins.
- **Alert Eval** depends on **Analyze** having populated sentiment_scores. Running every 5 minutes ensures near-real-time alerting.
- **Insights** depends on a full day's worth of analyzed data. Running at 06:00 UTC ensures the previous day is complete.
- **Reports** depend on both analyzed data and insights. Running at 07:00 (1 hour after insights) ensures insights are available for inclusion.

### 7.4 Failure Handling

```typescript
// Pattern used in all cron routes:

export async function POST(request: NextRequest): Promise<NextResponse> {
  const startTime = Date.now();

  try {
    // 1. Auth check
    const authHeader = request.headers.get("authorization");
    if (authHeader !== `Bearer ${process.env.CRON_SECRET}`) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    // 2. Idempotency check
    const lockKey = "cron:ingest";
    const lock = await acquireLock(lockKey, { ttlSeconds: 300 });
    if (!lock.acquired) {
      return NextResponse.json(
        { error: "Job already running", lock_holder: lock.holder },
        { status: 409 }
      );
    }

    try {
      // 3. Execute job
      const result = await runIngestionForAllPlatforms();

      // 4. Log success
      await logCronExecution({
        job: "ingest",
        status: "success",
        result,
        duration_ms: Date.now() - startTime,
      });

      return NextResponse.json(result);
    } finally {
      // 5. Always release lock
      await releaseLock(lockKey);
    }
  } catch (error) {
    // 6. Log failure
    await logCronExecution({
      job: "ingest",
      status: "error",
      error: error instanceof Error ? error.message : "Unknown error",
      duration_ms: Date.now() - startTime,
    });

    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}
```

### 7.5 Idempotency Strategy

**Ingestion idempotency:**
- Posts are upserted with `ON CONFLICT (platform_id, external_id) DO UPDATE`.
- Re-running ingestion for the same time window is safe; existing posts are updated (e.g., content edits), new posts are inserted.

**Analysis idempotency:**
- Only posts WITHOUT a corresponding `sentiment_scores` row are processed.
- If analysis partially fails, the next run picks up remaining unprocessed posts.
- A post cannot be analyzed twice (the LEFT JOIN exclusion ensures this).

**Alert evaluation idempotency:**
- Before creating a new alert_instance, the evaluator checks for an existing unresolved instance for the same rule within a cooldown window (default: `rule.window_minutes`).
- This prevents duplicate alerts for the same threshold breach.

**Report generation idempotency:**
- Reports are keyed on (type, period_start, period_end).
- A unique constraint prevents duplicate reports for the same period.
- If a report already exists for the period, the job skips it (or optionally regenerates if a `force` flag is set).

### 7.6 Distributed Lock Implementation

Using Supabase as the lock store (simple and requires no additional infrastructure):

```typescript
// src/lib/utils/lock.ts

import { createAdminClient } from "@/lib/supabase/admin";

interface LockResult {
  acquired: boolean;
  holder?: string;
}

export async function acquireLock(
  key: string,
  options: { ttlSeconds: number }
): Promise<LockResult> {
  const supabase = createAdminClient();
  const holder = `${process.env.VERCEL_URL ?? "local"}-${Date.now()}`;
  const expiresAt = new Date(Date.now() + options.ttlSeconds * 1000).toISOString();

  // Attempt to insert lock row; fails if key already exists and not expired
  const { data, error } = await supabase.rpc("acquire_cron_lock", {
    lock_key: key,
    lock_holder: holder,
    lock_expires_at: expiresAt,
  });

  if (error || !data) {
    return { acquired: false };
  }

  return { acquired: true };
}

export async function releaseLock(key: string): Promise<void> {
  const supabase = createAdminClient();
  await supabase.from("cron_locks").delete().eq("key", key);
}
```

Supporting SQL function:

```sql
-- This is an atomic lock acquisition using an advisory-style approach
CREATE OR REPLACE FUNCTION acquire_cron_lock(
  lock_key TEXT,
  lock_holder TEXT,
  lock_expires_at TIMESTAMPTZ
) RETURNS BOOLEAN AS $$
BEGIN
  -- Delete expired locks
  DELETE FROM cron_locks WHERE key = lock_key AND expires_at < NOW();

  -- Try to insert
  INSERT INTO cron_locks (key, holder, expires_at)
  VALUES (lock_key, lock_holder, lock_expires_at)
  ON CONFLICT (key) DO NOTHING;

  -- Check if we got it
  RETURN EXISTS (
    SELECT 1 FROM cron_locks
    WHERE key = lock_key AND holder = lock_holder
  );
END;
$$ LANGUAGE plpgsql;
```

---

## 8. Environment & Configuration

### 8.1 Environment Variables

```bash
# .env.example

# ============================================
# Supabase
# ============================================
NEXT_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...            # Public anon key (safe for browser)
SUPABASE_SERVICE_ROLE_KEY=eyJ...                 # Service role key (server-only, bypasses RLS)

# ============================================
# Social Platform APIs
# ============================================
TWITTER_BEARER_TOKEN=                            # Twitter API v2 Bearer Token
INSTAGRAM_ACCESS_TOKEN=                          # Instagram Graph API long-lived token
FACEBOOK_ACCESS_TOKEN=                           # Facebook Graph API Page token
TIKTOK_API_KEY=                                  # TikTok Research API key
TIKTOK_API_SECRET=                               # TikTok Research API secret
REDDIT_CLIENT_ID=                                # Reddit API OAuth client ID
REDDIT_CLIENT_SECRET=                            # Reddit API OAuth client secret
REDDIT_USER_AGENT=OdidoSense/1.0                 # Reddit requires a user agent

# ============================================
# AI / Claude
# ============================================
ANTHROPIC_API_KEY=sk-ant-...                     # Anthropic Claude API key

# ============================================
# Email (Resend)
# ============================================
RESEND_API_KEY=re_...                            # Resend API key
ALERT_FROM_EMAIL=alerts@sense.odido.nl           # Sender email for alerts

# ============================================
# Cron Security
# ============================================
CRON_SECRET=                                     # Shared secret for cron endpoint auth

# ============================================
# App Configuration
# ============================================
NEXT_PUBLIC_APP_URL=http://localhost:3000         # App base URL
NEXT_PUBLIC_APP_NAME=Odido Sense                 # Display name

# ============================================
# Ingestion Configuration
# ============================================
INGESTION_BATCH_SIZE=100                         # Max posts per platform per run
INGESTION_CONCURRENCY=3                          # Max parallel platform fetches
ANALYSIS_BATCH_SIZE=50                           # Max posts per analysis run
ANALYSIS_POSTS_PER_CLAUDE_CALL=10                # Posts batched per Claude API call

# ============================================
# Feature Flags (optional)
# ============================================
ENABLE_TWITTER=true
ENABLE_INSTAGRAM=true
ENABLE_FACEBOOK=true
ENABLE_TIKTOK=true
ENABLE_REDDIT=true
```

### 8.2 Next.js Configuration

```typescript
// next.config.ts

import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Enable server actions (stable in Next.js 15)
  experimental: {
    // typedRoutes: true,       // Enable if desired for type-safe links
  },

  images: {
    remotePatterns: [
      { protocol: "https", hostname: "*.supabase.co" },        // Supabase storage
      { protocol: "https", hostname: "pbs.twimg.com" },        // Twitter avatars
      { protocol: "https", hostname: "*.cdninstagram.com" },   // Instagram media
      { protocol: "https", hostname: "*.fbcdn.net" },          // Facebook media
      { protocol: "https", hostname: "*.tiktokcdn.com" },      // TikTok media
    ],
  },

  // Security headers
  async headers() {
    return [
      {
        source: "/(.*)",
        headers: [
          { key: "X-Frame-Options", value: "DENY" },
          { key: "X-Content-Type-Options", value: "nosniff" },
          { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
        ],
      },
    ];
  },
};

export default nextConfig;
```

### 8.3 Tailwind Configuration

```typescript
// tailwind.config.ts

import type { Config } from "tailwindcss";

const config: Config = {
  darkMode: ["class"],
  content: [
    "./src/**/*.{ts,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        // Odido brand colors
        brand: {
          50: "#f0f4ff",
          100: "#dbe4ff",
          200: "#bac8ff",
          300: "#91a7ff",
          400: "#748ffc",
          500: "#5c7cfa",    // Primary brand
          600: "#4c6ef5",
          700: "#4263eb",
          800: "#3b5bdb",
          900: "#364fc7",
        },
        // Sentiment colors
        sentiment: {
          positive: "#22c55e",   // green-500
          neutral: "#6b7280",    // gray-500
          negative: "#ef4444",   // red-500
        },
        // shadcn/ui CSS variable colors
        border: "hsl(var(--border))",
        input: "hsl(var(--input))",
        ring: "hsl(var(--ring))",
        background: "hsl(var(--background))",
        foreground: "hsl(var(--foreground))",
        primary: {
          DEFAULT: "hsl(var(--primary))",
          foreground: "hsl(var(--primary-foreground))",
        },
        secondary: {
          DEFAULT: "hsl(var(--secondary))",
          foreground: "hsl(var(--secondary-foreground))",
        },
        destructive: {
          DEFAULT: "hsl(var(--destructive))",
          foreground: "hsl(var(--destructive-foreground))",
        },
        muted: {
          DEFAULT: "hsl(var(--muted))",
          foreground: "hsl(var(--muted-foreground))",
        },
        accent: {
          DEFAULT: "hsl(var(--accent))",
          foreground: "hsl(var(--accent-foreground))",
        },
        popover: {
          DEFAULT: "hsl(var(--popover))",
          foreground: "hsl(var(--popover-foreground))",
        },
        card: {
          DEFAULT: "hsl(var(--card))",
          foreground: "hsl(var(--card-foreground))",
        },
        chart: {
          "1": "hsl(var(--chart-1))",
          "2": "hsl(var(--chart-2))",
          "3": "hsl(var(--chart-3))",
          "4": "hsl(var(--chart-4))",
          "5": "hsl(var(--chart-5))",
        },
      },
      borderRadius: {
        lg: "var(--radius)",
        md: "calc(var(--radius) - 2px)",
        sm: "calc(var(--radius) - 4px)",
      },
    },
  },
  plugins: [require("tailwindcss-animate")],
};

export default config;
```

### 8.4 TypeScript Configuration

```json
// tsconfig.json
{
  "compilerOptions": {
    "target": "ES2017",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": true,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "paths": {
      "@/*": ["./src/*"]
    }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules"]
}
```

### 8.5 Deployment Configuration

**Vercel project settings:**
- Framework preset: Next.js
- Build command: `next build`
- Output directory: `.next`
- Node.js version: 20.x
- Environment variables: all from `.env.example` set in Vercel dashboard

**Supabase project setup:**
1. Create project in Supabase dashboard
2. Run migrations via `supabase db push` or Supabase CLI
3. Configure auth: enable email/password provider
4. Set site URL and redirect URLs in auth settings
5. Generate TypeScript types: `supabase gen types typescript --project-id <id> > src/lib/supabase/types.ts`

---

## 9. Performance Considerations

### 9.1 Caching Strategy

```
Layer 1: Next.js Full Route Cache (static pages)
  - Not used heavily (dashboard is dynamic)

Layer 2: Next.js Data Cache (fetch/unstable_cache)
  - Summary cards: cached 60 seconds, tag "dashboard"
  - Trend data: cached 5 minutes, tag "trends"
  - Competitor comparison: cached 5 minutes, tag "competitors"
  - Reports list: cached 10 minutes, tag "reports"
  - Insights: cached 5 minutes, tag "insights"

Layer 3: Supabase Query Optimization
  - Indexes on hot query paths
  - Materialized views for heavy aggregations (optional future optimization)

Revalidation strategy:
  - Cron jobs call revalidateTag() after writing data
  - User mutations call revalidatePath() for the affected page
```

Implementation:

```typescript
// Example: cached dashboard data

import { unstable_cache } from "next/cache";

export const getCachedSummaryCards = unstable_cache(
  async (timeRange: TimeRange) => {
    return getSummaryCards(timeRange);
  },
  ["summary-cards"],
  {
    revalidate: 60,           // 60 seconds
    tags: ["dashboard"],
  }
);

// In cron job after ingestion:
import { revalidateTag } from "next/cache";

export async function POST(request: NextRequest) {
  // ... run ingestion ...
  revalidateTag("dashboard");
  revalidateTag("trends");
  // ...
}
```

### 9.2 Database Indexes

```sql
-- Performance-critical indexes

-- Posts table
CREATE INDEX idx_posts_posted_at ON posts (posted_at DESC);
CREATE INDEX idx_posts_platform_posted ON posts (platform_id, posted_at DESC);
CREATE INDEX idx_posts_competitor_posted ON posts (competitor_id, posted_at DESC);
CREATE UNIQUE INDEX idx_posts_platform_external ON posts (platform_id, external_id);
CREATE INDEX idx_posts_ingested_at ON posts (ingested_at DESC);

-- Sentiment scores
CREATE INDEX idx_sentiment_post ON sentiment_scores (post_id);
CREATE INDEX idx_sentiment_type ON sentiment_scores (sentiment);
CREATE INDEX idx_sentiment_analyzed ON sentiment_scores (analyzed_at DESC);
CREATE INDEX idx_sentiment_composite ON sentiment_scores (sentiment, analyzed_at DESC);

-- For finding unprocessed posts (analysis pipeline)
CREATE INDEX idx_posts_no_sentiment ON posts (id)
  WHERE id NOT IN (SELECT post_id FROM sentiment_scores);
-- Alternative: use LEFT JOIN approach in query, which Postgres optimizes well
-- with the idx_sentiment_post index

-- Topics
CREATE INDEX idx_topics_slug ON topics (slug);
CREATE INDEX idx_post_topics_post ON post_topics (post_id);
CREATE INDEX idx_post_topics_topic ON post_topics (topic_id);

-- Alerts
CREATE INDEX idx_alert_instances_rule ON alert_instances (alert_rule_id);
CREATE INDEX idx_alert_instances_status ON alert_instances (resolved_at)
  WHERE resolved_at IS NULL;  -- Partial index for active alerts

-- Reports
CREATE INDEX idx_reports_type_period ON reports (type, period_start DESC);

-- Insights
CREATE INDEX idx_insights_generated ON insights (generated_at DESC);
CREATE INDEX idx_insights_severity ON insights (severity, generated_at DESC);
```

### 9.3 Batch Processing Strategy

**Ingestion batching:**

```typescript
// src/lib/ingestion/ingest.ts

export async function runIngestionForAllPlatforms(): Promise<IngestionResult> {
  const supabase = createAdminClient();

  // Fetch enabled platforms
  const { data: platforms } = await supabase
    .from("platforms")
    .select("*")
    .eq("enabled", true);

  // Process platforms with concurrency limit
  const concurrency = parseInt(process.env.INGESTION_CONCURRENCY ?? "3");
  const results = await pMap(
    platforms ?? [],
    async (platform) => {
      const adapter = getAdapter(platform.slug);
      const config = platform.metadata as PlatformMetadata;

      try {
        const rawPosts = await adapter.fetchPosts(config);
        const normalized = adapter.normalizePosts(rawPosts, platform.id);
        const upsertResult = await upsertPosts(supabase, normalized);
        return { slug: platform.slug, ...upsertResult, errors: [] };
      } catch (error) {
        return {
          slug: platform.slug,
          inserted: 0,
          updated: 0,
          errors: [error instanceof Error ? error.message : "Unknown error"],
        };
      }
    },
    { concurrency }
  );

  return { success: true, platforms: results, duration_ms: 0 };
}
```

**Analysis batching:**

```typescript
// src/lib/analysis/sentiment.ts

const POSTS_PER_CALL = parseInt(process.env.ANALYSIS_POSTS_PER_CLAUDE_CALL ?? "10");
const MAX_BATCH = parseInt(process.env.ANALYSIS_BATCH_SIZE ?? "50");

export async function analyzeUnprocessedPosts(options?: {
  batchSize?: number;
}): Promise<AnalysisResult> {
  const supabase = createAdminClient();
  const batchSize = options?.batchSize ?? MAX_BATCH;

  // Fetch unprocessed posts
  const { data: posts } = await supabase
    .from("posts")
    .select("id, content, platform_id")
    .not("id", "in", supabase.from("sentiment_scores").select("post_id"))
    .order("ingested_at", { ascending: true })
    .limit(batchSize);

  if (!posts?.length) return { success: true, processed: 0, failed: 0, errors: [] };

  // Split into sub-batches for Claude API
  const chunks = chunkArray(posts, POSTS_PER_CALL);
  let processed = 0;
  let failed = 0;
  const errors: string[] = [];

  for (const chunk of chunks) {
    try {
      const results = await classifyBatch(chunk);
      await persistResults(supabase, results);
      processed += chunk.length;
    } catch (error) {
      failed += chunk.length;
      errors.push(error instanceof Error ? error.message : "Unknown error");
    }
  }

  return { success: true, processed, failed, errors, duration_ms: 0 };
}
```

### 9.4 Claude API Optimization

**Batch prompt for sentiment classification:**

```typescript
// src/lib/analysis/prompts.ts

export function buildSentimentBatchPrompt(posts: { index: number; content: string }[]): string {
  return `You are a brand sentiment analyst for Odido, a Dutch telecommunications company.

Analyze each social media post below and classify its sentiment toward Odido (or the telecom industry in the Netherlands). For each post, provide:
1. sentiment: "positive", "neutral", or "negative"
2. confidence: a float between 0.0 and 1.0
3. topics: up to 5 relevant topic tags (lowercase, underscored)

Common topics include: network_quality, pricing, customer_service, coverage, speed, billing, app_experience, store_experience, promotions, outage, porting, roaming, 5g, fiber, brand_perception.

Posts to analyze:
${posts.map((p) => `[POST ${p.index}]: ${p.content}`).join("\n\n")}

Respond with ONLY valid JSON in this exact format:
{
  "results": [
    {
      "post_index": 0,
      "sentiment": "positive",
      "confidence": 0.92,
      "topics": ["network_quality", "5g"]
    }
  ]
}`;
}
```

**Token optimization:**
- Batch 10 posts per call to amortize system prompt cost
- Use `claude-sonnet-4-20250514` for cost efficiency on high-volume classification
- Set `max_tokens: 2048` to prevent runaway responses
- Content truncation: limit post content to 500 characters for classification (full content stored in DB)

### 9.5 Query Optimization Patterns

**Efficient sentiment aggregation using Supabase RPC:**

```sql
-- supabase/migrations/007_rpc_functions.sql

-- Get sentiment counts for a time range
CREATE OR REPLACE FUNCTION get_sentiment_counts(since_date TIMESTAMPTZ)
RETURNS TABLE(sentiment TEXT, count BIGINT) AS $$
  SELECT
    ss.sentiment::TEXT,
    COUNT(*)
  FROM sentiment_scores ss
  JOIN posts p ON p.id = ss.post_id
  WHERE p.posted_at >= since_date
    AND p.competitor_id IS NULL  -- Odido posts only
  GROUP BY ss.sentiment;
$$ LANGUAGE SQL STABLE;

-- Get trend data grouped by time bucket
CREATE OR REPLACE FUNCTION get_sentiment_trend(
  start_date TIMESTAMPTZ,
  end_date TIMESTAMPTZ,
  bucket TEXT DEFAULT 'day'
) RETURNS TABLE(
  period TIMESTAMPTZ,
  positive BIGINT,
  neutral BIGINT,
  negative BIGINT,
  total BIGINT
) AS $$
  SELECT
    date_trunc(bucket, p.posted_at) AS period,
    COUNT(*) FILTER (WHERE ss.sentiment = 'positive') AS positive,
    COUNT(*) FILTER (WHERE ss.sentiment = 'neutral') AS neutral,
    COUNT(*) FILTER (WHERE ss.sentiment = 'negative') AS negative,
    COUNT(*) AS total
  FROM posts p
  JOIN sentiment_scores ss ON ss.post_id = p.id
  WHERE p.posted_at BETWEEN start_date AND end_date
    AND p.competitor_id IS NULL
  GROUP BY date_trunc(bucket, p.posted_at)
  ORDER BY period;
$$ LANGUAGE SQL STABLE;

-- Get top topics with sentiment breakdown
CREATE OR REPLACE FUNCTION get_topic_breakdown(
  start_date TIMESTAMPTZ,
  end_date TIMESTAMPTZ,
  topic_limit INT DEFAULT 10
) RETURNS TABLE(
  topic_name TEXT,
  topic_slug TEXT,
  total BIGINT,
  positive BIGINT,
  neutral BIGINT,
  negative BIGINT
) AS $$
  SELECT
    t.name AS topic_name,
    t.slug AS topic_slug,
    COUNT(*) AS total,
    COUNT(*) FILTER (WHERE ss.sentiment = 'positive') AS positive,
    COUNT(*) FILTER (WHERE ss.sentiment = 'neutral') AS neutral,
    COUNT(*) FILTER (WHERE ss.sentiment = 'negative') AS negative
  FROM post_topics pt
  JOIN topics t ON t.id = pt.topic_id
  JOIN posts p ON p.id = pt.post_id
  JOIN sentiment_scores ss ON ss.post_id = p.id
  WHERE p.posted_at BETWEEN start_date AND end_date
  GROUP BY t.name, t.slug
  ORDER BY total DESC
  LIMIT topic_limit;
$$ LANGUAGE SQL STABLE;

-- Get competitor comparison data
CREATE OR REPLACE FUNCTION get_competitor_comparison(
  start_date TIMESTAMPTZ,
  end_date TIMESTAMPTZ
) RETURNS TABLE(
  entity_name TEXT,
  total_posts BIGINT,
  positive_pct NUMERIC,
  neutral_pct NUMERIC,
  negative_pct NUMERIC
) AS $$
  WITH entity_posts AS (
    SELECT
      COALESCE(c.name, 'Odido') AS entity_name,
      p.id AS post_id,
      ss.sentiment
    FROM posts p
    JOIN sentiment_scores ss ON ss.post_id = p.id
    LEFT JOIN competitors c ON c.id = p.competitor_id
    WHERE p.posted_at BETWEEN start_date AND end_date
  )
  SELECT
    entity_name,
    COUNT(*) AS total_posts,
    ROUND(100.0 * COUNT(*) FILTER (WHERE sentiment = 'positive') / NULLIF(COUNT(*), 0), 1) AS positive_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE sentiment = 'neutral') / NULLIF(COUNT(*), 0), 1) AS neutral_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE sentiment = 'negative') / NULLIF(COUNT(*), 0), 1) AS negative_pct
  FROM entity_posts
  GROUP BY entity_name
  ORDER BY total_posts DESC;
$$ LANGUAGE SQL STABLE;

-- Get platform post counts
CREATE OR REPLACE FUNCTION get_platform_post_counts(since_date TIMESTAMPTZ)
RETURNS TABLE(name TEXT, count BIGINT) AS $$
  SELECT pl.name, COUNT(p.id)
  FROM platforms pl
  LEFT JOIN posts p ON p.platform_id = pl.id AND p.posted_at >= since_date
  GROUP BY pl.name
  ORDER BY COUNT(p.id) DESC;
$$ LANGUAGE SQL STABLE;

-- Get average confidence
CREATE OR REPLACE FUNCTION get_avg_confidence(since_date TIMESTAMPTZ)
RETURNS TABLE(avg NUMERIC) AS $$
  SELECT ROUND(AVG(ss.confidence)::NUMERIC, 2) AS avg
  FROM sentiment_scores ss
  JOIN posts p ON p.id = ss.post_id
  WHERE p.posted_at >= since_date;
$$ LANGUAGE SQL STABLE;
```

### 9.6 Pagination Strategy

All list endpoints use cursor-based pagination for consistent performance:

```typescript
// Server action pagination pattern
export async function getRecentPosts(params: {
  limit?: number;
  sentiment?: SentimentType | "all";
  cursor?: string;            // post.id of last item
}): Promise<{ posts: PostWithSentiment[]; nextCursor: string | null }> {
  const supabase = await createServerClient();
  const limit = params.limit ?? 25;

  let query = supabase
    .from("posts")
    .select(`
      *,
      platforms(name, slug, icon_url),
      sentiment_scores(sentiment, confidence)
    `)
    .is("competitor_id", null)
    .order("posted_at", { ascending: false })
    .limit(limit + 1);  // Fetch one extra to detect next page

  if (params.cursor) {
    query = query.lt("id", params.cursor);
  }

  if (params.sentiment && params.sentiment !== "all") {
    query = query.eq("sentiment_scores.sentiment", params.sentiment);
  }

  const { data } = await query;

  const hasMore = (data?.length ?? 0) > limit;
  const posts = (data ?? []).slice(0, limit);
  const nextCursor = hasMore ? posts[posts.length - 1].id : null;

  return { posts, nextCursor };
}
```

---

## 10. Implementation Order

### 10.1 Phase Overview

```
Phase 1: Foundation (US-001 to US-006)           ~3 days
Phase 2: Ingestion Pipeline (US-007 to US-012)    ~4 days
Phase 3: Analysis Pipeline (US-013 to US-014)     ~2 days
Phase 4: App Shell & Auth (US-015)                ~2 days
Phase 5: Dashboard (US-016 to US-018)             ~3 days
Phase 6: Trends & Competitors (US-019 to US-022)  ~3 days
Phase 7: Alerts (US-023 to US-026)                ~3 days
Phase 8: AI Insights & Reports (US-027 to US-030) ~3 days
Phase 9: Response Suggestions (US-031 to US-032)  ~2 days
Phase 10: Settings & Customization (US-033 to US-035) ~2 days
                                            TOTAL: ~27 days
```

### 10.2 Detailed Build Sequence with Dependency Graph

```
PHASE 1: FOUNDATION
====================

  US-001: Core DB schema (posts, platforms)
    |
    +-- No dependencies. Start here.
    +-- Deliverables:
    |     - supabase/migrations/001_platforms_and_posts.sql
    |     - supabase/seed.sql (platform seed data)
    |     - src/lib/supabase/types.ts (regenerate)
    |
    v
  US-002: Sentiment & topics schema -----> depends on US-001 (posts FK)
    |
    +-- Deliverables:
    |     - supabase/migrations/002_sentiment_and_topics.sql
    |     - src/lib/supabase/types.ts (regenerate)
    |
    v
  US-003: Competitors schema -----------> depends on US-001 (posts FK)
    |
    +-- Deliverables:
    |     - supabase/migrations/003_competitors.sql
    |     - src/lib/supabase/types.ts (regenerate)
    |
    v
  US-004: Alerts schema -----------------> no table FK deps, but logically after core schema
    |
    +-- Deliverables:
    |     - supabase/migrations/004_alerts.sql
    |
    v
  US-005: Reports & insights schema -----> no table FK deps
    |
    +-- Deliverables:
    |     - supabase/migrations/005_reports_insights.sql
    |
    v
  US-006: User profiles schema ----------> depends on Supabase Auth (auth.users)
    |
    +-- Deliverables:
    |     - supabase/migrations/006_user_profiles.sql (includes RLS policies)
    |     - src/lib/supabase/types.ts (final regenerate)
    |
    +-- ALSO in Phase 1 (parallel with schema work):
    |     - Project scaffolding: next.config.ts, tailwind.config.ts, tsconfig.json
    |     - Install dependencies
    |     - Set up shadcn/ui
    |     - Set up Supabase client files (client.ts, server.ts, admin.ts)
    |     - Set up folder structure
    v

PHASE 2: INGESTION PIPELINE
=============================

  US-007: Ingestion abstraction layer ----> depends on US-001 (posts table)
    |
    +-- Deliverables:
    |     - src/lib/ingestion/types.ts
    |     - src/lib/ingestion/ingest.ts
    |     - src/lib/ingestion/registry.ts
    |     - src/lib/utils/rate-limiter.ts
    |     - src/lib/utils/retry.ts
    |     - src/lib/utils/batch.ts
    |
    +-- US-008 through US-012 can be built IN PARALLEL after US-007:
    |
    +----> US-008: Twitter adapter
    |        - src/lib/ingestion/adapters/twitter.ts
    |
    +----> US-009: Instagram adapter
    |        - src/lib/ingestion/adapters/instagram.ts
    |
    +----> US-010: Facebook adapter
    |        - src/lib/ingestion/adapters/facebook.ts
    |
    +----> US-011: TikTok adapter
    |        - src/lib/ingestion/adapters/tiktok.ts
    |
    +----> US-012: Reddit adapter
             - src/lib/ingestion/adapters/reddit.ts


PHASE 3: ANALYSIS PIPELINE
============================

  US-013: AI sentiment classification ----> depends on US-002 (sentiment_scores, topics tables)
    |                                        depends on US-007 (posts exist to analyze)
    +-- Deliverables:
    |     - src/lib/analysis/sentiment.ts
    |     - src/lib/analysis/prompts.ts
    |     - Zod validation schemas
    |
    v
  US-014: Cron jobs for ingest + analyze -> depends on US-007 (ingestion) + US-013 (analysis)
    |
    +-- Deliverables:
    |     - src/app/api/cron/ingest/route.ts
    |     - src/app/api/cron/analyze/route.ts
    |     - vercel.json (cron schedule)
    v

PHASE 4: APP SHELL & AUTH
===========================

  US-015: Layout, navigation, auth -------> depends on US-006 (user_profiles for role badge)
    |
    +-- Deliverables:
    |     - src/app/layout.tsx
    |     - src/app/(auth)/layout.tsx
    |     - src/app/(auth)/login/page.tsx
    |     - src/app/(auth)/signup/page.tsx
    |     - src/app/(app)/layout.tsx
    |     - src/components/layout/sidebar.tsx
    |     - src/components/layout/header.tsx
    |     - src/components/layout/mobile-nav.tsx
    |     - src/components/layout/user-menu.tsx
    |     - src/components/layout/role-badge.tsx
    |     - middleware.ts
    |     - src/app/api/auth/callback/route.ts
    |     - src/actions/auth.ts
    |     - src/hooks/use-user.ts
    v

PHASE 5: DASHBOARD
===================

  US-016: Summary cards ------------------> depends on US-015 (app shell)
    |                                        depends on US-002 (sentiment data to display)
    +-- Deliverables:
    |     - src/app/(app)/dashboard/page.tsx
    |     - src/components/dashboard/summary-cards.tsx
    |     - src/actions/dashboard.ts (getSummaryCards)
    |     - src/components/dashboard/time-range-selector.tsx
    |
    v
  US-017: Sentiment pie chart ------------> depends on US-016 (dashboard page exists)
    |
    +-- Deliverables:
    |     - src/components/dashboard/sentiment-pie-chart.tsx
    |     - src/actions/dashboard.ts (getSentimentBreakdown)
    |
    v
  US-018: Recent posts feed --------------> depends on US-016 (dashboard page exists)
    |
    +-- Deliverables:
    |     - src/components/dashboard/recent-posts-feed.tsx
    |     - src/components/dashboard/post-card.tsx
    |     - src/components/shared/sentiment-badge.tsx
    |     - src/components/shared/platform-icon.tsx
    |     - src/actions/dashboard.ts (getRecentPosts)
    v

PHASE 6: TRENDS & COMPETITORS
===============================

  US-019: Historical trends page ---------> depends on US-015 (app shell)
    |                                        depends on US-002 (sentiment data)
    +-- Deliverables:
    |     - src/app/(app)/trends/page.tsx
    |     - src/components/trends/sentiment-line-chart.tsx
    |     - src/components/trends/date-range-picker.tsx
    |     - src/components/trends/group-by-toggle.tsx
    |     - src/actions/trends.ts (getTrendData)
    |
    v
  US-020: Topic breakdown ----------------> depends on US-019 (trends page exists)
    |
    +-- Deliverables:
    |     - src/components/trends/topic-bar-chart.tsx
    |     - src/actions/trends.ts (getTopicBreakdown)
    |
    v
  US-021: Competitor comparison page -----> depends on US-015 (app shell)
    |                                        depends on US-003 (competitors schema)
    +-- Deliverables:
    |     - src/app/(app)/competitors/page.tsx
    |     - src/components/competitors/comparison-chart.tsx
    |     - src/components/competitors/competitor-card.tsx
    |     - src/actions/competitors.ts (getComparisonData)
    |
    v
  US-022: Competitor management ----------> depends on US-003 (competitors table)
    |
    +-- Deliverables:
    |     - src/app/(app)/settings/competitors/page.tsx
    |     - src/components/settings/competitor-form.tsx
    |     - src/components/settings/competitor-list.tsx
    |     - src/actions/competitors.ts (CRUD actions)
    v

PHASE 7: ALERTS
================

  US-023: Alert rules config page --------> depends on US-004 (alert_rules table)
    |                                        depends on US-015 (app shell)
    +-- Deliverables:
    |     - src/app/(app)/alerts/page.tsx
    |     - src/components/alerts/rule-form.tsx
    |     - src/components/alerts/rule-list.tsx
    |     - src/actions/alerts.ts (CRUD alert rules)
    |
    v
  US-024: Alert evaluation engine --------> depends on US-004 (alerts schema)
    |                                        depends on US-013 (sentiment data exists)
    +-- Deliverables:
    |     - src/lib/alerts/evaluate.ts
    |     - src/app/api/cron/alerts/route.ts
    |
    v
  US-025: Alert notifications ------------> depends on US-024 (alert instances created)
    |
    +-- Deliverables:
    |     - src/lib/alerts/notify.ts
    |     - Email template (React Email)
    |
    v
  US-026: Alert history UI ---------------> depends on US-023 (alerts page exists)
    |                                        depends on US-024 (alert instances exist)
    +-- Deliverables:
    |     - src/components/alerts/alert-history.tsx
    |     - src/components/alerts/alert-status-badge.tsx
    |     - src/actions/alerts.ts (getAlertHistory, acknowledgeAlert)
    v

PHASE 8: AI INSIGHTS & REPORTS
================================

  US-027: Insights engine ----------------> depends on US-005 (insights table)
    |                                        depends on US-013 (sentiment data to analyze)
    +-- Deliverables:
    |     - src/lib/analysis/insights.ts
    |     - src/app/api/cron/insights/route.ts
    |
    v
  US-028: Insights display panel ---------> depends on US-027 (insights exist)
    |                                        depends on US-016 (dashboard page)
    +-- Deliverables:
    |     - src/components/dashboard/insights-panel.tsx
    |     - src/actions/dashboard.ts (getLatestInsights)
    |
    v
  US-029: Report generation --------------> depends on US-005 (reports table)
    |                                        depends on US-027 (insights for inclusion)
    +-- Deliverables:
    |     - src/lib/reports/generate.ts
    |     - src/app/api/cron/reports/route.ts
    |
    v
  US-030: Reports listing & detail -------> depends on US-029 (reports exist)
    |                                        depends on US-015 (app shell)
    +-- Deliverables:
    |     - src/app/(app)/reports/page.tsx
    |     - src/app/(app)/reports/[id]/page.tsx
    |     - src/components/reports/report-list.tsx
    |     - src/components/reports/report-detail.tsx
    |     - src/components/reports/report-type-badge.tsx
    |     - src/actions/reports.ts
    v

PHASE 9: RESPONSE SUGGESTIONS
===============================

  US-031: Response suggestion engine -----> depends on US-013 (sentiment data)
    |
    +-- Deliverables:
    |     - src/lib/analysis/responses.ts
    |
    v
  US-032: Response suggestion UI ---------> depends on US-031 (suggestion engine)
    |                                        depends on US-018 (posts feed exists)
    +-- Deliverables:
    |     - src/components/dashboard/post-detail-drawer.tsx
    |     - src/actions/posts.ts (getPostById, getResponseSuggestions)
    v

PHASE 10: SETTINGS & CUSTOMIZATION
====================================

  US-033: Platform settings page ---------> depends on US-001 (platforms table)
    |                                        depends on US-015 (app shell)
    +-- Deliverables:
    |     - src/app/(app)/settings/platforms/page.tsx
    |     - src/components/settings/platform-list.tsx
    |     - src/actions/settings.ts (getPlatforms, updatePlatformSettings)
    |
    v
  US-034: User profile page --------------> depends on US-006 (user_profiles table)
    |                                        depends on US-015 (app shell)
    +-- Deliverables:
    |     - src/app/(app)/settings/profile/page.tsx
    |     - src/components/settings/profile-form.tsx
    |     - src/actions/settings.ts (getUserProfile, updateUserProfile)
    |
    v
  US-035: Role-based dashboard -----------> depends on US-034 (user has role set)
    |                                        depends on US-016-018 (dashboard sections exist)
    |                                        depends on US-028 (insights panel exists)
    +-- Deliverables:
    |     - Modify src/app/(app)/dashboard/page.tsx
    |     - Role-conditional section ordering
    v
    DONE
```

### 10.3 Visual Dependency Graph

```
US-001 ─┬─> US-002 ──> US-013 ──> US-014
        |              ^    |
        ├─> US-003     |    ├──> US-024 ──> US-025
        |              |    |         |
        |              |    |         v
        |              |    |    US-026
        |              |    |
        |              |    ├──> US-027 ──> US-028
        |              |    |         |
        |              |    |         v
        |              |    |    US-029 ──> US-030
        |              |    |
        |              |    └──> US-031 ──> US-032
        |              |
        ├─> US-007 ────┘
        |     |
        |     ├──> US-008 ─┐
        |     ├──> US-009  ├─ (all parallel)
        |     ├──> US-010  |
        |     ├──> US-011  |
        |     └──> US-012 ─┘
        |
US-004 ─┴──> US-023 ──> US-024
        |
US-005 ─┴──> US-027
        |    US-029
        |
US-006 ─┴──> US-015 ──> US-016 ──> US-017
                    |         |
                    |         └──> US-018 ──> US-032
                    |
                    ├──> US-019 ──> US-020
                    |
                    ├──> US-021
                    |
                    ├──> US-022
                    |
                    ├──> US-023
                    |
                    ├──> US-030
                    |
                    ├──> US-033
                    |
                    └──> US-034 ──> US-035
```

### 10.4 Recommended Sprint Assignment (2-week sprints)

**Sprint 1 (Days 1-10): Foundation + Backend Pipelines**
- Phase 1: US-001 through US-006 (database schema + project setup)
- Phase 2: US-007 through US-012 (ingestion pipeline + all adapters)
- Phase 3: US-013 through US-014 (analysis pipeline + cron jobs)
- Goal: End-to-end data pipeline running. Posts ingested and analyzed on schedule.

**Sprint 2 (Days 11-20): UI + Core Features**
- Phase 4: US-015 (app shell, auth)
- Phase 5: US-016 through US-018 (dashboard)
- Phase 6: US-019 through US-022 (trends + competitors)
- Goal: Users can log in and see dashboards with real data.

**Sprint 3 (Days 21-27): Alerts + Intelligence + Polish**
- Phase 7: US-023 through US-026 (alerts system)
- Phase 8: US-027 through US-030 (insights + reports)
- Phase 9: US-031 through US-032 (response suggestions)
- Phase 10: US-033 through US-035 (settings + customization)
- Goal: Feature-complete application.

---

## Appendix A: Core Type Definitions

```typescript
// src/types/domain.ts

export type SentimentType = "positive" | "neutral" | "negative";

export type UserRole = "marketing" | "customer_service" | "executive" | "admin";

export type AlertMetric = "negative_pct" | "positive_pct" | "volume_spike" | "avg_confidence";

export type AlertComparison = "gt" | "lt" | "eq";

export type ReportType = "daily" | "weekly" | "monthly" | "custom";

export type InsightCategory = "trend" | "anomaly" | "opportunity" | "risk";

export type InsightSeverity = "info" | "warning" | "critical";

export type TimeRange = "24h" | "7d" | "30d" | "90d" | "custom";

export type PlatformSlug = "twitter" | "instagram" | "facebook" | "tiktok" | "reddit";

export type ResponseTone = "empathetic" | "informational" | "escalation";

export interface PlatformMetadata {
  keywords: string[];
  handles: string[];
  hashtags: string[];
  subreddits?: string[];   // Reddit-specific
}

export interface NotificationPreferences {
  email_enabled: boolean;
  email_frequency: "immediate" | "hourly" | "daily";
  alert_severities: InsightSeverity[];
}

export interface PostWithSentiment {
  id: string;
  platform: { name: string; slug: PlatformSlug; icon_url: string };
  author_handle: string;
  author_name: string;
  content: string;
  media_url: string | null;
  post_url: string;
  posted_at: string;
  sentiment: SentimentType | null;
  confidence: number | null;
  topics: string[];
}

export interface ResponseSuggestion {
  tone: ResponseTone;
  text: string;
}

export interface ReportContent {
  executive_summary: string;
  metrics: {
    total_posts: number;
    positive_pct: number;
    neutral_pct: number;
    negative_pct: number;
    avg_confidence: number;
    delta_from_previous: {
      total_posts: number;
      positive_pct: number;
      negative_pct: number;
    };
  };
  sentiment_breakdown: {
    by_platform: Record<PlatformSlug, { positive: number; neutral: number; negative: number }>;
    by_day: { date: string; positive: number; neutral: number; negative: number }[];
  };
  top_topics: { name: string; count: number; sentiment: SentimentType }[];
  top_posts: PostWithSentiment[];
  insights: { content: string; category: InsightCategory; severity: InsightSeverity }[];
  recommendations: string[];
}
```

## Appendix B: Key Library Dependencies

```json
// package.json (relevant dependencies)
{
  "dependencies": {
    "next": "^15.1.0",
    "react": "^19.0.0",
    "react-dom": "^19.0.0",
    "@supabase/supabase-js": "^2.47.0",
    "@supabase/ssr": "^0.5.0",
    "@anthropic-ai/sdk": "^0.39.0",
    "recharts": "^2.15.0",
    "resend": "^4.1.0",
    "zod": "^3.24.0",
    "date-fns": "^4.1.0",
    "p-map": "^7.0.0",
    "class-variance-authority": "^0.7.1",
    "clsx": "^2.1.0",
    "tailwind-merge": "^2.6.0",
    "lucide-react": "^0.469.0",
    "@radix-ui/react-dialog": "^1.1.0",
    "@radix-ui/react-dropdown-menu": "^2.1.0",
    "@radix-ui/react-tabs": "^1.1.0",
    "@radix-ui/react-tooltip": "^1.1.0",
    "@radix-ui/react-switch": "^1.1.0",
    "@radix-ui/react-select": "^2.1.0",
    "@radix-ui/react-popover": "^1.1.0",
    "@radix-ui/react-scroll-area": "^1.2.0",
    "@radix-ui/react-separator": "^1.1.0",
    "@radix-ui/react-label": "^2.1.0",
    "@radix-ui/react-avatar": "^1.1.0",
    "@radix-ui/react-slot": "^1.1.0",
    "tailwindcss-animate": "^1.0.7"
  },
  "devDependencies": {
    "typescript": "^5.7.0",
    "@types/react": "^19.0.0",
    "@types/react-dom": "^19.0.0",
    "@types/node": "^22.0.0",
    "tailwindcss": "^3.4.0",
    "postcss": "^8.4.0",
    "autoprefixer": "^10.4.0",
    "eslint": "^9.0.0",
    "eslint-config-next": "^15.1.0",
    "prettier": "^3.4.0",
    "prettier-plugin-tailwindcss": "^0.6.0",
    "supabase": "^2.0.0"
  }
}
```

## Appendix C: Database Schema Summary (ERD)

```
+------------------+       +---------------------+       +------------------+
| platforms        |       | posts               |       | competitors      |
+------------------+       +---------------------+       +------------------+
| id (uuid PK)    |<------| id (uuid PK)        |------>| id (uuid PK)    |
| name             |       | platform_id (FK)    |       | name             |
| slug (unique)    |       | external_id         |       | slug (unique)    |
| icon_url         |       | author_handle       |       | keywords text[]  |
| enabled          |       | author_name         |       | logo_url         |
| metadata (jsonb) |       | content             |       | enabled          |
| created_at       |       | media_url           |       | created_at       |
+------------------+       | post_url            |       +------------------+
                           | posted_at           |
                           | ingested_at         |
                           | competitor_id (FK)  |
                           | metadata (jsonb)    |
                           +----------+----------+
                                      |
                        +-------------+-------------+
                        |                           |
              +---------+---------+       +---------+---------+
              | sentiment_scores  |       | post_topics       |
              +-------------------+       +-------------------+
              | id (uuid PK)     |       | post_id (FK)      |
              | post_id (FK)     |       | topic_id (FK)     |
              | sentiment (enum) |       | (composite PK)    |
              | confidence       |       +--------+----------+
              | model_version    |                |
              | analyzed_at      |       +--------+----------+
              +-------------------+       | topics            |
                                         +-------------------+
                                         | id (uuid PK)     |
                                         | name              |
                                         | slug (unique)     |
                                         | created_at        |
                                         +-------------------+

+------------------+       +---------------------+
| alert_rules      |       | alert_instances     |
+------------------+       +---------------------+
| id (uuid PK)    |<------| id (uuid PK)        |
| name             |       | alert_rule_id (FK)  |
| metric (enum)   |       | triggered_at        |
| threshold        |       | metric_value        |
| comparison (enum)|       | resolved_at         |
| window_minutes   |       | acknowledged_by     |
| enabled          |       +---------------------+
| notify_email     |
| notify_webhook   |
| created_at       |
+------------------+

+------------------+       +---------------------+
| reports          |       | insights            |
+------------------+       +---------------------+
| id (uuid PK)    |<------| id (uuid PK)        |
| title            |       | report_id (FK null) |
| type (enum)     |       | content             |
| content (jsonb) |       | category            |
| generated_at     |       | severity (enum)     |
| period_start     |       | generated_at        |
| period_end       |       +---------------------+
+------------------+

+------------------+       +---------------------+
| user_profiles    |       | auth.users          |
+------------------+       | (Supabase managed)  |
| id (uuid PK)    |       +---------------------+
| user_id (FK) ---|------->| id (uuid PK)        |
| role (enum)     |       | email               |
| display_name     |       | ...                 |
| notification_    |       +---------------------+
|   preferences    |
|   (jsonb)        |
| created_at       |
+------------------+

+------------------+
| cron_locks       |
+------------------+
| key (text PK)   |
| holder           |
| expires_at       |
+------------------+
```

---

*This document is the authoritative technical blueprint for Odido Sense. All implementation decisions should reference this document. Deviations should be discussed and documented as amendments.*
