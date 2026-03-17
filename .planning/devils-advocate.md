# Devil's Advocate Review: Odido Sense PRD

**Reviewer role:** Devil's Advocate — Odido Sense team
**Date:** 2026-02-10
**PRD reviewed:** `/Users/dwayne/Odido/PRD.md`
**Verdict:** The PRD describes an ambitious and valuable product, but it is overscoped for a v1, underspecified on critical operational realities, and carries serious cost and compliance risks that could kill the project before it delivers value. Below is a section-by-section teardown with proposed fixes for every issue raised.

---

## 1. PRD Gaps & Missing Requirements

### 1.1 Missing User Stories

| # | Missing Story | Why It Matters |
|---|--------------|----------------|
| M-01 | **Onboarding / first-run experience** | A brand-new user logs in and sees... an empty dashboard. There is no user story for zero-state screens, seed data, or a guided setup wizard. The product will feel broken on day one. |
| M-02 | **Search and filtering across posts** | US-018 gives a "recent posts feed" filtered by sentiment. But there is no full-text search, date filtering, platform filtering, or author search across the entire posts corpus. Customer service needs this desperately. |
| M-03 | **Post detail page / deep-link** | US-032 mentions a "post detail modal/drawer" but there is no standalone post detail page. What if a user lands on a link from an alert email? There is no routable URL for a single post. |
| M-04 | **Error states and empty states for every page** | No user story covers what happens when data is missing, APIs are down, or analysis is pending. Every page needs a defined empty state and error state. |
| M-05 | **Manual re-analysis / override of sentiment** | AI gets it wrong. Sarcasm, Dutch slang, telecom jargon. There is no way for a human to correct a misclassified post. Without this, trust in the tool erodes. |
| M-06 | **Bulk actions on posts** | Customer service may want to mark posts as "handled," "escalated," or "irrelevant." There is no workflow state on posts at all. |
| M-07 | **Dashboard refresh / real-time updates** | The PRD explicitly lists "No real-time WebSocket streaming" as a non-goal, but never specifies how the dashboard updates. Full page reload? Revalidation interval? This is undefined. |
| M-08 | **Audit log** | Who changed an alert rule? Who acknowledged an alert? Who edited competitor keywords? There is no audit trail. |
| M-09 | **Data export** | No CSV or JSON export of posts, sentiment data, or trend data. Analysts will want this immediately. |
| M-10 | **Multi-language detection and handling** | The non-goals say "no sentiment analysis for non-English content in v1" but does not specify what happens to non-English posts. Are they ingested but unanalyzed? Silently dropped? Flagged? Odido operates in the Netherlands -- a significant portion of social mentions will be in Dutch. This is a critical gap. |
| M-11 | **Health check / system status page** | No way for admins to see if ingestion is running, when the last cron fired, or whether platform APIs are healthy. |

### 1.2 Incomplete or Ambiguous Acceptance Criteria

- **US-007 (Abstraction layer):** Says "Add error handling for API failures with structured error responses" but does not define what "structured" means. No error taxonomy. No retry policy. No dead-letter queue for failed ingestions.
- **US-008 through US-012 (Platform adapters):** Every adapter story says "Handle pagination for batch ingestion." How many pages? What is the maximum posts per ingestion cycle? What happens when pagination takes longer than the cron interval? None of this is specified.
- **US-013 (Sentiment classification):** Says "processes them in batches" but does not specify batch size, concurrency limits, or what happens when a batch partially fails. Does one bad post poison the entire batch?
- **US-014 (Cron jobs):** No acceptance criteria for logging, monitoring, or failure alerting on the cron jobs themselves. If the cron silently fails for 8 hours, nobody knows.
- **US-006 (User profiles):** Users can "select" their role. In a real organization, role assignment should be admin-controlled, not self-service. A customer service rep should not be able to make themselves an admin.
- **US-024 (Alert evaluation):** Does not specify deduplication. If a threshold is exceeded for 3 consecutive evaluation cycles, does it fire 3 alerts or 1? This needs a cooldown / suppress-duplicate mechanism.
- **US-029 (Report generation):** "Report content (JSON)" is vague. No schema is defined. No acceptance criteria for what happens when there is insufficient data to generate a meaningful report.

### 1.3 Uncovered Edge Cases

- **Duplicate posts across platforms:** A user cross-posts the same complaint on Twitter and Reddit. The system ingests both. They are analyzed separately. Sentiment metrics are inflated. There is no deduplication across platforms.
- **Deleted or edited posts:** What happens when a social media post is deleted or edited after ingestion? The tool shows stale data indefinitely.
- **Viral posts with massive engagement:** A single post gets 50,000 retweets. Is each retweet a separate post? If so, volume metrics are wildly skewed.
- **Bot and spam content:** No mention of bot detection or spam filtering. Social platforms are awash in bot content. Ingesting it corrupts sentiment data.
- **API credential rotation:** Social platform tokens expire. Instagram tokens expire after 60 days. There is no story for token refresh or credential management.
- **Cron overlap:** What if an ingestion cron job takes longer than the cron interval? Does the next invocation start while the previous is still running? This causes duplicate processing or race conditions.

---

## 2. Technical Risks & Concerns

### 2.1 Social Media API Access: The Cost and Feasibility Crisis

This is the single biggest risk in the entire PRD. Let me be blunt: **the cost and access model for 5 platform APIs is not viable at the implied budget level.**

| Platform | API Tier Needed | Cost | Access Constraints |
|----------|----------------|------|--------------------|
| **Twitter/X** | Pro tier (for search/recent with decent volume) | **$5,000/month** | Basic tier ($100/mo) gives 10,000 tweets/month read -- that is potentially insufficient for brand monitoring. Pro gives 1M tweets/month. The free tier gives zero search capability. |
| **Instagram** | Graph API (Business/Creator account required) | Free (with Facebook app) | Cannot search arbitrary public posts by keyword. Can only monitor mentions of your own business account and hashtag searches (limited to 30 unique hashtags per 7 days per account). This makes broad competitor monitoring nearly impossible. |
| **Facebook** | Graph API | Free (with approved app) | Public post search was removed years ago. You can only monitor your own Page mentions. The PRD's assumption of "public post search" is **incorrect** -- this endpoint does not exist for most apps. |
| **TikTok** | Research API | Free (academic/research) | Requires formal application. Approval takes weeks to months. Limited to academic and research purposes -- a commercial brand monitoring tool may not qualify. Query API has limited rate limits. |
| **Reddit** | Free API | Free | 100 requests/minute for OAuth apps. This is actually the most accessible platform. But Reddit recently tightened API access and may require payment for high-volume commercial use. |

**Total realistic API cost for Twitter alone: $5,000/month.** The PRD does not acknowledge this anywhere.

**Proposed solution:**
1. **Start with Reddit and Twitter Basic only** for v1. Reddit is free and accessible. Twitter Basic ($100/mo) gives enough for proof-of-concept.
2. **Consider a social listening aggregator** like Brandwatch, Mention, or Talkwalker that handles all platform access under one subscription. Their APIs are designed for exactly this use case. Cost: $500-2000/month, but you get all platforms, historical data, and no individual API headaches.
3. **Add a "mock data" adapter** for development and demo purposes. This is critical for platforms where API access is pending or denied.
4. **Be honest in the PRD** about which platforms are confirmed-accessible vs. aspirational.

### 2.2 Claude API Costs: The Hidden Budget Bomb

The PRD calls for Claude API usage in three places:
1. **Sentiment classification** (every single post)
2. **Insight generation** (periodic summaries)
3. **Response suggestions** (on-demand per negative post)

Let's do the math:

| Scenario | Posts/month | Tokens/post (in+out) | Cost (Claude Haiku) | Cost (Claude Sonnet) |
|----------|------------|----------------------|---------------------|----------------------|
| Low volume | 5,000 | ~800 | ~$2-4 | ~$12-20 |
| Medium volume | 50,000 | ~800 | ~$20-40 | ~$120-200 |
| High volume (crisis) | 500,000 | ~800 | ~$200-400 | ~$1,200-2,000 |

Plus insight generation (much larger context windows) and response suggestions.

**This is manageable IF you use the right model.** But the PRD just says "Claude API" without specifying which model.

**Proposed solution:**
1. **Use Claude Haiku for sentiment classification.** It is fast, cheap, and accurate enough for 3-class classification. Save Sonnet/Opus for insight generation and response suggestions where quality matters more.
2. **Use Claude's Batch API** for sentiment classification. You get 50% cost reduction and it is designed for exactly this: processing queues of items that do not need instant responses.
3. **Define a token budget** in the PRD. Set a monthly ceiling and alert when approaching it.
4. **Cache common responses.** If the same post template appears 1,000 times (e.g., retweets with identical text), classify once and apply to all.
5. **Consider a local classifier as a first pass.** A simple keyword/regex pre-filter could route obviously positive ("love Odido!") or obviously negative ("Odido is terrible") posts away from the AI, reserving Claude for ambiguous content.

### 2.3 Rate Limiting: The Cron Job Time Bomb

Each platform has different rate limits:
- Twitter: 300 requests/15 min (Basic), 450/15 min (Pro)
- Reddit: 100 requests/min
- Instagram: 200 calls/hour
- TikTok: varies by endpoint

The PRD says "implement backoff/retry" but does not specify:
- What happens to the cron job while backing off? Does it block? Time out?
- What if backoff pushes processing past the next cron interval?
- How do we track which posts were fetched vs. which were missed due to rate limits?
- Is there a circuit breaker pattern to stop hammering a failing API?

**Proposed solution:**
1. **Implement a proper job queue** (Inngest, Trigger.dev, or BullMQ) instead of raw cron jobs. Jobs can retry, have visibility, and do not overlap.
2. **Per-platform rate limit tracking** stored in the database or Redis. Each adapter checks remaining quota before making requests.
3. **Partial ingestion recovery:** If ingestion is interrupted, store a cursor/checkpoint so the next run resumes where it left off rather than starting over.
4. **Add US-014 acceptance criteria** for: maximum execution time, overlap prevention (mutex), failure alerting, and checkpoint/resume.

### 2.4 Data Freshness: "Real-time" Is a Lie

The PRD title says "real-time monitoring" and the dashboard is called "Real-time sentiment dashboard" (US-016). But the architecture is cron-based polling, explicitly listed as a non-goal to avoid WebSockets.

With Vercel Cron Jobs, the minimum interval is 1 minute (on Pro plan) but practically you would run ingestion every 5-15 minutes to avoid rate limits. Then analysis runs as a separate cron, adding another 5-15 minutes. A post could be **30+ minutes old** before it appears on the dashboard.

This is not "real-time." It is "near-time" at best, and calling it real-time sets false expectations.

**Proposed solution:**
1. **Rename to "near-real-time monitoring"** or just "monitoring." Do not overpromise.
2. **Add a "Last updated" timestamp** prominently on the dashboard so users know data freshness.
3. **For v2, consider server-sent events (SSE)** via Next.js API routes to push updates to the dashboard without full page reloads. This is much simpler than WebSockets and works with Vercel.
4. **Implement `revalidatePath` or `revalidateTag`** in Next.js to refresh dashboard data on a configurable interval without manual refresh.

### 2.5 Supabase Free Tier: Will This Scale?

The PRD does not specify which Supabase tier is assumed. If free tier:

| Limit | Free Tier | Concern |
|-------|-----------|---------|
| Database size | 500 MB | At ~1KB per post row + sentiment + topics, 500K posts = ~500MB. You hit this in months. |
| API requests | Unlimited (but 500K edge function invocations/month) | Cron jobs calling Supabase edge functions will eat this. |
| Realtime connections | 200 concurrent | Fine for internal tool. |
| Storage | 1 GB | Media URLs are external, so this is likely fine. |
| Branching | Not available | Development workflow is limited. |

The bigger concern is **query performance.** Complex aggregation queries (sentiment by time bucket, by platform, by competitor, over date ranges) on 100K+ rows without proper indexing will be slow. The PRD defines a few indexes but does not plan for materialized views or pre-aggregated summary tables.

**Proposed solution:**
1. **Budget for Supabase Pro ($25/month)** from day one. The free tier is for prototyping, not production.
2. **Create materialized views** or summary tables for dashboard KPIs. Pre-aggregate daily sentiment counts instead of computing them on every page load.
3. **Add a data retention policy.** Do we really need individual posts older than 90 days? Archive or aggregate old data.
4. **Plan indexes explicitly** in the PRD. The current index plan is minimal. At minimum, add: `posts(posted_at)`, `posts(platform_id, posted_at)`, `sentiment_scores(post_id)`, `posts(competitor_id, posted_at)`.

---

## 3. Product & UX Concerns

### 3.1 Scope: 35 User Stories Is Not a v1

35 user stories spanning 5 platform integrations, 3 AI pipelines, 3 role-based dashboards, alert systems, report generation, competitor benchmarking, and response suggestions is not a minimum viable product. It is a mature product roadmap crammed into a single release.

The risk: the team builds everything to 60% quality instead of building a core set of features to 100% quality. The result is a tool that does everything poorly and nothing well.

**Proposed solution:** See Section 7 for a detailed MVP scope reduction.

### 3.2 Three Dashboards Before Proving One

US-035 defines three different dashboard layouts for marketing, customer service, and executive roles. This means:
- 3x the design work
- 3x the testing surface
- Complex conditional rendering logic
- Harder to iterate (every change must consider 3 contexts)

And we do not yet know if the dashboard layout we designed for any role is correct. We have not validated with users.

**Proposed solution:**
1. **v1: One dashboard for all roles.** Include all widgets. Let users scroll to what they care about.
2. **v2: Add user-customizable widget arrangement** (drag-and-drop or toggle visibility) rather than prescriptive role-based layouts. This is more flexible and requires less assumption about user needs.
3. **Collect usage analytics** (which widgets do users of each role actually look at?) before designing role-specific layouts.

### 3.3 Competitor Tracking: Significant Complexity for Uncertain Value

Competitor tracking (US-003, US-021, US-022) adds:
- Additional API calls (2x-5x depending on competitor count) eating into rate limits and API budgets
- Additional database complexity (nullable FK, separate queries)
- Additional UI surface (competitor management page, comparison charts)
- Additional AI cost (analyzing competitor posts too)

And the fundamental question: can we even get accurate competitor data? If we cannot get reliable Odido data from all 5 platforms, competitor data will be even spottier.

**Proposed solution:**
1. **Cut competitor tracking from v1 entirely.** Focus on making Odido's own sentiment monitoring excellent.
2. **v2: Add competitor tracking** once the core pipeline is proven and API access is stable.
3. **If competitors are truly essential:** Limit to 1-2 competitors and Reddit-only (where data access is most reliable) as a proof of concept.

### 3.4 Response Suggestions Without Reply Capability

US-031/US-032 generate response suggestions for negative posts. The user then has to:
1. Read the suggestion
2. Click "Copy"
3. Open the social platform in another tab
4. Find the post
5. Paste the response
6. Potentially edit it for context

This is a 6-step workflow for something that should be 2 steps. The friction may be high enough that users stop using the feature entirely.

**Proposed solution:**
1. **For v1, this is acceptable** but manage expectations. Label it "Draft Responses" not "Response Suggestions" to signal it is a starting point.
2. **Add a "Open in Platform" deep link** next to each suggestion that takes the user directly to the reply interface on the social platform. This cuts the workflow to 4 steps.
3. **Track usage.** If copy-button clicks are low, the feature is not delivering value and should be rethought.
4. **v2: Integrate with platform APIs for direct reply** (Twitter and Facebook support this through their APIs).

### 3.5 Auto-Generated Reports: Who Reads These?

US-029/US-030 build a full report generation and viewing system. In my experience, auto-generated reports are the most-built and least-read feature in analytics tools. People want dashboards they can interact with, not static documents.

**Proposed solution:**
1. **Cut report generation from v1.** The dashboard and insights panel (US-028) cover the same need interactively.
2. **If reports are non-negotiable:** Start with a simple "Export current dashboard as PDF" (using browser print) instead of building a separate report engine.
3. **v2: Add scheduled email digests** (a summary email with key metrics) instead of full reports. These are more likely to be consumed.

---

## 4. Security & Compliance

### 4.1 GDPR: This Is a Minefield

The tool stores:
- `author_handle` (personally identifiable)
- `author_name` (personally identifiable)
- `content` (may contain personal data)
- `post_url` (links to identifiable profile)

Under GDPR (and the Dutch UAVG specifically), this constitutes processing of personal data. Key concerns:

1. **Legal basis:** What is the legal basis for processing? "Legitimate interest" is the likely argument, but it requires a documented Legitimate Interest Assessment (LIA).
2. **Right to erasure:** If a person requests deletion of their data under Article 17, can the system honor that? There is no user story for this.
3. **Data minimization:** Do we need to store `author_name`? Or is `author_handle` sufficient?
4. **Purpose limitation:** Data ingested for sentiment analysis must not be repurposed (e.g., for targeted marketing lists).
5. **Data Protection Impact Assessment (DPIA):** Systematic monitoring of public social media content likely requires a DPIA under Article 35.

**Proposed solution:**
1. **Conduct a DPIA before building.** This is not optional under EU law for systematic monitoring.
2. **Add a data subject access/deletion API** (US-XXX) that can purge all data for a given author_handle across all tables.
3. **Pseudonymize author data** where possible. Store hashed handles; only resolve to real handles in the UI layer. This reduces risk if the database is breached.
4. **Define a retention policy:** Auto-delete individual post data after 90 days. Keep only aggregated/anonymized data beyond that.
5. **Add a privacy notice** disclosing the monitoring to users whose data is processed (this may be required for systematic monitoring).
6. **Consult with Odido's DPO (Data Protection Officer)** before proceeding.

### 4.2 Data Retention: No Policy Defined

The PRD has no mention of data retention or deletion. The database will grow indefinitely. This creates:
- Storage cost issues (see 2.5)
- GDPR compliance risk (see 4.1)
- Query performance degradation over time
- Stale data polluting trend analysis (is sentiment from 2 years ago relevant?)

**Proposed solution:**
1. **Define retention tiers:**
   - Hot data (0-90 days): Full post data, queryable in UI
   - Warm data (90-365 days): Aggregated daily summaries, individual posts archived
   - Cold data (365+ days): Only monthly aggregates retained, individual data purged
2. **Add a user story for data lifecycle management** including automated purge jobs.
3. **Add `deleted_at` soft-delete column** to posts table for graceful deletion.

### 4.3 API Key Security

The PRD lists 8+ API keys as environment variables. Concerns:
- **No mention of secret rotation.** What happens when a key is compromised?
- **No mention of least-privilege access.** Are all keys full-access or scoped to read-only?
- **Vercel environment variables** are accessible to all team members by default. Is that appropriate for production API keys?
- **No encryption at rest** for sensitive configuration (alert webhook URLs could contain auth tokens).

**Proposed solution:**
1. **Use Vercel's "Sensitive" environment variable flag** for all API keys (hidden after creation).
2. **Document required scopes** for each API key (all should be read-only).
3. **Implement key rotation reminders** -- Instagram tokens expire after 60 days, others may too.
4. **Consider a secrets manager** (e.g., Vault, Doppler) if the team grows beyond 3 people.

### 4.4 Row Level Security: Insufficient Design

US-006 says "users can read/update their own profile, admins can read all." But what about:
- **Posts table:** No RLS defined. All authenticated users see all posts? That is probably fine for an internal tool but should be explicit.
- **Alert rules:** Can a marketing user edit customer service alert rules? The schema does not tie rules to users or roles.
- **Reports:** Can a customer service user see executive reports? Should they?
- **Settings pages:** Role-based access to settings is not defined. Can non-admins change platform configurations?

**Proposed solution:**
1. **Define RLS policies for every table**, not just user_profiles. Even if the policy is "all authenticated users can read," make it explicit.
2. **Add role-based access control** at the application layer for settings pages (admin-only).
3. **Add `created_by` columns** to alert_rules and reports for ownership tracking.
4. **Add a user story for RBAC middleware** that protects admin routes.

---

## 5. Scalability Concerns

### 5.1 Viral Event Scenario

Odido has a major network outage. Twitter explodes with 100,000 complaints in 6 hours. This is exactly the scenario where the tool is most needed and most likely to break.

What happens:
1. **Ingestion:** Twitter rate limits cap at 300 requests/15min (Basic). We can fetch maybe 3,000-10,000 tweets before being throttled. The other 90,000+ are missed entirely.
2. **Analysis:** 10,000 posts in the analysis queue. At ~2 seconds per Claude API call, sequential processing takes 5.5 hours. The backlog is insurmountable.
3. **Dashboard:** The aggregation queries slow to a crawl as the posts table swells.
4. **Alerts:** Every single evaluation triggers alerts. The notification system sends hundreds of emails/webhooks, potentially getting rate-limited by Resend.

**Proposed solution:**
1. **Implement an ingestion priority system.** During high-volume events, sample instead of attempting exhaustive collection. A representative sample of 5,000 posts gives statistically valid sentiment percentages.
2. **Batch Claude API calls aggressively.** Send 10-20 posts per API call with a structured prompt. Claude handles this well and it is 10-20x more efficient.
3. **Pre-aggregate as you ingest.** Increment counters in a summary table during ingestion rather than computing aggregates on read.
4. **Add alert throttling.** Maximum one notification per rule per hour during high-volume events.
5. **Use database connection pooling** (Supabase has this via PgBouncer, but it needs to be configured and the connection string differs).

### 5.2 Database Query Performance

The dashboard makes several expensive queries on every load:
- Count posts in last 24h
- Calculate sentiment percentage split
- Find most active platform
- Fetch latest 50 posts with joined sentiment
- Aggregate trends by time bucket

With 100K+ posts, these queries without materialized views will take 1-5 seconds each. A dashboard that takes 10+ seconds to load is a dashboard nobody uses.

**Proposed solution:**
1. **Create a `daily_sentiment_summary` materialized view** (or table) refreshed by cron. Dashboard reads from summary, not raw data.
2. **Add `EXPLAIN ANALYZE` benchmarks** to acceptance criteria for database-heavy user stories. Define performance budgets (e.g., dashboard loads in <2s).
3. **Implement cursor-based pagination** for the posts feed instead of OFFSET (which degrades with scale).
4. **Add composite indexes** aligned with actual query patterns: `(platform_id, posted_at DESC)`, `(competitor_id, posted_at DESC)`, `(posted_at DESC, sentiment)`.

### 5.3 AI Analysis Backlog

If ingestion runs every 5 minutes and analysis runs every 15 minutes, and a single analysis run can only process N posts before timing out (Vercel serverless has a 10-second default / 60-second Pro limit), then:
- Analysis throughput must exceed ingestion throughput, always
- If it falls behind, the backlog grows unboundedly

**Proposed solution:**
1. **Process analysis inline during ingestion** for low-volume periods (batch the posts just ingested).
2. **Set a maximum backlog size.** If >1,000 unanalyzed posts, switch to batch mode (Claude Batch API) and process in bulk.
3. **Add a monitoring metric** for "unanalyzed post count" visible on an admin status page.
4. **Set analysis timeout and partial-completion handling.** If the cron times out, mark progress so the next run continues where it left off.

---

## 6. Alternative Approaches & Recommendations

### 6.1 Social Listening Aggregator vs. Individual APIs

**Recommendation: Seriously consider using a social listening aggregator API.**

| Approach | Pros | Cons |
|----------|------|------|
| Individual APIs | Full control, no middleman, cheaper at low volume | 5 different auth flows, 5 different rate limits, $5K+/mo for Twitter alone, Instagram/Facebook keyword search is basically impossible |
| Aggregator (Brandwatch, Mention, Talkwalker, Brand24) | Single API, all platforms, historical data, built-in deduplication, built-in spam filtering | Monthly subscription ($500-2K/mo), less control over data freshness, vendor dependency |

For a team building a v1, the aggregator approach eliminates the single hardest part of this project (reliable multi-platform data ingestion) and lets you focus on the differentiating features (AI analysis, dashboards, alerts).

**Specific recommendation:** Evaluate **Brand24 API** ($79-399/month depending on volume) or **Mention API** (from $41/month). They cover all 5 platforms, handle rate limits internally, and provide normalized data.

**If individual APIs are chosen anyway:** Be honest that Facebook and Instagram coverage will be limited to own-page mentions only, and TikTok may not be available at all.

### 6.2 Server-Sent Events for Dashboard Updates

Instead of page reload or nothing:

```
Current PRD approach: User loads page -> sees stale data -> manually refreshes -> sees slightly less stale data
```

**Recommendation:** Use Next.js `revalidatePath` with a short interval (30-60 seconds) for near-real-time dashboard updates. This is zero additional infrastructure. For more active updates, SSE via a Next.js API route is simple and works on Vercel:

```typescript
// /app/api/updates/route.ts
export async function GET() {
  const stream = new ReadableStream({...});
  return new Response(stream, {
    headers: { 'Content-Type': 'text/event-stream' }
  });
}
```

This is far simpler than WebSockets and does not violate the "no WebSocket" non-goal.

### 6.3 Job Queue vs. Raw Cron

Vercel Cron Jobs are fine for triggering, but the actual work should be managed by a proper job system.

**Recommendation:** Use **Inngest** or **Trigger.dev** (both have generous free tiers and integrate with Next.js).

Benefits over raw cron:
- **Automatic retry** with configurable backoff
- **Concurrency control** (prevent overlapping jobs)
- **Visibility** (see job history, failures, durations in a dashboard)
- **Fan-out** (one cron trigger fans out to per-platform ingestion jobs)
- **Step functions** (ingest -> analyze -> alert in a single reliable pipeline)

This addresses multiple concerns raised in this document (cron overlap, failure handling, monitoring).

### 6.4 Claude Batch API for Cost Savings

The Claude Batch API provides **50% cost reduction** for workloads that can tolerate up to 24-hour completion times. Sentiment classification is a perfect fit:
- Posts do not need instant classification
- Batch sizes of 100-1000 posts are efficient
- Results can be processed asynchronously

**Recommendation:** Use the Batch API for all sentiment classification. Use the standard API only for on-demand response suggestions (which need instant results).

### 6.5 Consider a Simpler AI Strategy for Classification

Three-class sentiment classification (positive/neutral/negative) is a well-solved problem. Claude is powerful but arguably overkill for this specific task.

**Alternative approach:**
1. **First pass:** Use a lightweight local model or even a lexicon-based classifier (VADER, TextBlob) for obvious cases (estimated 60-70% of posts).
2. **Second pass:** Send ambiguous posts to Claude Haiku for nuanced classification.
3. **Reserve Claude Sonnet** for insight generation and response suggestions where reasoning quality matters.

This could reduce AI costs by 60-70% while maintaining quality where it counts.

---

## 7. Proposed MVP Scope (If I Were PM for a Day)

### 7.1 The True MVP: 14 User Stories

The goal of the MVP is to answer one question: **"What is the sentiment about Odido on social media right now, and is it getting better or worse?"**

Everything else is a nice-to-have.

#### Phase 0: Foundation (3 stories, ~2 days)
| Story | Description | Rationale |
|-------|-------------|-----------|
| US-001 | Core database schema (posts, platforms) | Need somewhere to put data |
| US-002 | Sentiment and topics schema | Need somewhere to put analysis |
| US-006 | User profiles and auth schema (simplified: single role) | Need login |

#### Phase 1: Data Pipeline (3 stories, ~3 days)
| Story | Description | Rationale |
|-------|-------------|-----------|
| US-007 | Ingestion abstraction layer | Foundation for adapters |
| US-012 | Reddit adapter (start here -- free, accessible, good data) | First real data source |
| US-013 | AI sentiment classification (using Claude Haiku Batch API) | Core value proposition |

#### Phase 2: Dashboard (4 stories, ~4 days)
| Story | Description | Rationale |
|-------|-------------|-----------|
| US-015 | App layout, nav, auth (simplified: no role badge, basic sidebar) | Need a shell |
| US-016 | Dashboard summary cards | High-level KPIs |
| US-017 | Sentiment pie chart | Visual breakdown |
| US-018 | Recent posts feed with sentiment badges | Drill-down capability |

#### Phase 3: Time Series (2 stories, ~2 days)
| Story | Description | Rationale |
|-------|-------------|-----------|
| US-019 | Historical trend line chart | "Is it getting better or worse?" |
| US-014 | Cron jobs for ingestion + analysis | Keep it running |

#### Phase 4: Second Platform (2 stories, ~2 days)
| Story | Description | Rationale |
|-------|-------------|-----------|
| US-008 | Twitter/X adapter (if budget allows) | Second data source, biggest volume |
| NEW | Mock data adapter (for demo and platforms without API access) | Essential for demoing the full vision |

**Total: 14 stories, ~13 days for a single developer.**

### 7.2 What Gets Cut from v1

| Cut | Stories | Rationale |
|-----|---------|-----------|
| Competitor tracking | US-003, US-021, US-022 | Doubles API costs and complexity. Add after core is proven. |
| Alert system | US-004, US-023, US-024, US-025, US-026 | Valuable but complex. v1 users can check the dashboard manually. |
| Report generation | US-005 (partial), US-029, US-030 | Dashboards are the report. Add later if users ask for it. |
| AI insights engine | US-027, US-028 | Nice to have, expensive to run, unproven value. |
| Response suggestions | US-031, US-032 | Useful but not core to the monitoring mission. |
| Role-based dashboards | US-035 | One dashboard for everyone in v1. |
| Instagram adapter | US-009 | Limited API access for keyword search. Wait for aggregator. |
| Facebook adapter | US-010 | Public post search does not exist. Nearly useless without it. |
| TikTok adapter | US-011 | Research API access is uncertain. Do not block v1 on it. |
| Platform settings UI | US-033 | Use environment variables for v1. Build UI when there is more to configure. |
| Notification preferences | US-034 | No alerts = no notifications to configure. |

### 7.3 Recommended Build Order

```
Week 1: Foundation + Reddit Pipeline + Basic Dashboard
  Day 1-2: Database schema, auth, project setup
  Day 3-4: Reddit adapter + ingestion + Claude Haiku classification
  Day 5: Dashboard layout + summary cards + pie chart

Week 2: Polish + Trends + Second Platform
  Day 6-7: Recent posts feed + filtering + post detail
  Day 8-9: Historical trend chart + date range picker
  Day 10: Cron jobs + Twitter adapter (or mock adapter)
  Day 11: Testing, bug fixes, polish

Week 3: Demo Prep + v1.1 Planning
  Day 12: Load testing with realistic data volumes
  Day 13: Demo preparation, stakeholder walkthrough
```

### 7.4 Fastest Path to a Demo-able Product

**3-day speed run to a demo:**

1. **Day 1 morning:** Set up Next.js + Supabase + shadcn/ui. Create all database tables. Implement Supabase auth.
2. **Day 1 afternoon:** Build Reddit adapter. Run first ingestion. Populate database with real Odido mentions.
3. **Day 2 morning:** Implement Claude Haiku sentiment classification. Analyze all ingested posts.
4. **Day 2 afternoon:** Build dashboard: summary cards + pie chart + recent posts feed.
5. **Day 3 morning:** Build trend chart page. Set up cron jobs.
6. **Day 3 afternoon:** Polish, test, deploy to Vercel. Demo-ready.

This gives you a working product that ingests real Reddit data about Odido, classifies sentiment with AI, and displays it on a clean dashboard with historical trends. It is limited but functional and demonstrates the core value proposition.

---

## Summary of Critical Actions

| Priority | Action | Risk if Ignored |
|----------|--------|-----------------|
| **P0** | Validate Twitter/X API access and budget. The $5K/mo Pro tier may be a dealbreaker. | Project scope is based on impossible assumptions. |
| **P0** | Conduct a GDPR/DPIA assessment before writing code. | Legal liability for Odido. |
| **P0** | Reduce v1 scope to 14-16 stories. Ship core monitoring first. | Team burns out building 35 stories; nothing ships. |
| **P1** | Choose an AI model strategy (Haiku for classification, Sonnet for insights). | 10x cost overrun on Claude API. |
| **P1** | Evaluate a social listening aggregator (Brand24, Mention). | Months wasted building platform adapters that may not work. |
| **P1** | Implement a job queue (Inngest/Trigger.dev) instead of raw crons. | Silent failures, overlapping jobs, no observability. |
| **P2** | Define data retention policy and implement purge jobs. | Database grows unbounded, GDPR violation. |
| **P2** | Add monitoring, health checks, and admin status page. | System fails silently; nobody knows. |
| **P2** | Plan for the viral scenario (ingestion sampling, batch analysis, alert throttling). | Tool breaks exactly when it is needed most. |

---

*This review is intended to strengthen the product, not to block it. Every criticism above comes with a proposed path forward. The core idea -- AI-powered brand sentiment monitoring for Odido -- is sound. The execution plan just needs to be more realistic about costs, scope, and regulatory constraints. Ship less, ship better, ship sooner.*
