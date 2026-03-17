# Backend Services Design -- Odido Sense

This document provides the complete backend services architecture for Odido Sense: the Social Brand Sentiment Tool. It covers every server-side pipeline, integration, and processing engine referenced in the PRD.

---

## Table of Contents

1. [Ingestion Layer (US-007 to US-012)](#1-ingestion-layer)
2. [AI Analysis Pipeline (US-013)](#2-ai-analysis-pipeline)
3. [Alert Engine (US-024, US-025)](#3-alert-engine)
4. [AI Insights Engine (US-027)](#4-ai-insights-engine)
5. [Report Generation (US-029)](#5-report-generation)
6. [Response Suggestions (US-031)](#6-response-suggestions)

---

## 1. Ingestion Layer

**Files:** `/lib/ingestion/types.ts`, `/lib/ingestion/ingest.ts`, `/lib/ingestion/adapters/*.ts`

### 1.1 Core Type Definitions (`/lib/ingestion/types.ts`)

```typescript
// ---------------------------------------------------------------------------
// Normalized social post -- the canonical shape every adapter must produce
// ---------------------------------------------------------------------------
export interface SocialPost {
  /** Unique identifier on the source platform (e.g. tweet ID, Reddit fullname) */
  externalId: string;

  /** Slug of the originating platform: 'twitter' | 'instagram' | 'facebook' | 'tiktok' | 'reddit' */
  platformSlug: string;

  /** Author's public handle / username */
  authorHandle: string;

  /** Author's display name (may equal authorHandle if unavailable) */
  authorName: string;

  /** Full text content of the post / comment */
  content: string;

  /** URL to any attached image or video thumbnail, null if none */
  mediaUrl: string | null;

  /** Permalink to the original post on the platform */
  postUrl: string;

  /** When the post was originally published */
  postedAt: Date;

  /** Arbitrary platform-specific data we want to preserve (engagement counts, etc.) */
  metadata: Record<string, unknown>;
}

// ---------------------------------------------------------------------------
// Platform adapter contract -- every platform module must implement this
// ---------------------------------------------------------------------------
export interface PlatformAdapter {
  /** Human-readable platform name */
  readonly platformName: string;

  /** Must match the slug stored in the `platforms` table */
  readonly platformSlug: string;

  /**
   * Fetch raw posts from the platform API.
   *
   * @param keywords  - Search terms / hashtags to query
   * @param since     - Only fetch posts published after this timestamp
   * @param maxResults - Maximum number of posts to return per call
   * @returns Raw API response data (platform-specific shape)
   */
  fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<unknown[]>;

  /**
   * Transform raw API data into normalized SocialPost objects.
   *
   * @param rawPosts - Array of raw objects returned by fetchPosts
   * @returns Normalized SocialPost array ready for DB insertion
   */
  normalizePosts(rawPosts: unknown[]): SocialPost[];
}

// ---------------------------------------------------------------------------
// Adapter factory -- registry keyed by platform slug
// ---------------------------------------------------------------------------
export type AdapterRegistry = Record<string, PlatformAdapter>;

// ---------------------------------------------------------------------------
// Ingestion result -- returned by the ingest server action
// ---------------------------------------------------------------------------
export interface IngestionResult {
  platformSlug: string;
  fetched: number;
  inserted: number;
  duplicatesSkipped: number;
  errors: IngestionError[];
}

export interface IngestionError {
  externalId: string | null;
  message: string;
  timestamp: Date;
}

// ---------------------------------------------------------------------------
// Rate-limit configuration per platform
// ---------------------------------------------------------------------------
export interface RateLimitConfig {
  /** Max requests allowed in the window */
  maxRequests: number;
  /** Window duration in milliseconds */
  windowMs: number;
  /** Delay between consecutive requests in ms (polite pacing) */
  delayBetweenRequestsMs: number;
  /** Maximum number of retries on 429 / 5xx */
  maxRetries: number;
  /** Base delay for exponential backoff in ms */
  backoffBaseMs: number;
}
```

### 1.2 Rate Limiting and Backoff Strategy

Each platform has different API quotas. We maintain a per-platform `RateLimitConfig` and a shared backoff utility.

**Rate limit settings table:**

| Platform   | Requests / window | Window     | Pacing delay | Max retries | Backoff base |
|------------|-------------------|------------|--------------|-------------|--------------|
| Twitter/X  | 300 req           | 15 min     | 3 100 ms     | 5           | 1 000 ms     |
| Instagram  | 200 req           | 1 hour     | 18 000 ms    | 4           | 2 000 ms     |
| Facebook   | 200 req           | 1 hour     | 18 000 ms    | 4           | 2 000 ms     |
| TikTok     | 100 req           | 1 min      | 600 ms       | 5           | 1 000 ms     |
| Reddit     | 100 req           | 1 min      | 600 ms       | 5           | 1 000 ms     |

**Backoff utility (`/lib/ingestion/rate-limit.ts`):**

```typescript
import { RateLimitConfig } from './types';

const PLATFORM_RATE_LIMITS: Record<string, RateLimitConfig> = {
  twitter: {
    maxRequests: 300,
    windowMs: 15 * 60 * 1000,
    delayBetweenRequestsMs: 3_100,
    maxRetries: 5,
    backoffBaseMs: 1_000,
  },
  instagram: {
    maxRequests: 200,
    windowMs: 60 * 60 * 1000,
    delayBetweenRequestsMs: 18_000,
    maxRetries: 4,
    backoffBaseMs: 2_000,
  },
  facebook: {
    maxRequests: 200,
    windowMs: 60 * 60 * 1000,
    delayBetweenRequestsMs: 18_000,
    maxRetries: 4,
    backoffBaseMs: 2_000,
  },
  tiktok: {
    maxRequests: 100,
    windowMs: 60 * 1000,
    delayBetweenRequestsMs: 600,
    maxRetries: 5,
    backoffBaseMs: 1_000,
  },
  reddit: {
    maxRequests: 100,
    windowMs: 60 * 1000,
    delayBetweenRequestsMs: 600,
    maxRetries: 5,
    backoffBaseMs: 1_000,
  },
};

export function getRateLimitConfig(platformSlug: string): RateLimitConfig {
  return PLATFORM_RATE_LIMITS[platformSlug] ?? {
    maxRequests: 60,
    windowMs: 60 * 1000,
    delayBetweenRequestsMs: 1_000,
    maxRetries: 3,
    backoffBaseMs: 1_000,
  };
}

/**
 * Execute an async function with exponential backoff on retryable errors.
 * Retries on HTTP 429 (rate limit) and 5xx (server errors).
 */
export async function withBackoff<T>(
  fn: () => Promise<T>,
  config: RateLimitConfig,
): Promise<T> {
  let attempt = 0;
  while (true) {
    try {
      return await fn();
    } catch (error: unknown) {
      attempt++;
      const status = (error as { status?: number }).status;
      const isRetryable = status === 429 || (status !== undefined && status >= 500);

      if (!isRetryable || attempt >= config.maxRetries) {
        throw error;
      }

      // Exponential backoff with jitter
      const delay = config.backoffBaseMs * Math.pow(2, attempt) + Math.random() * 500;
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
}

/**
 * Simple async delay for pacing between requests.
 */
export function paceDelay(config: RateLimitConfig): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, config.delayBetweenRequestsMs));
}
```

### 1.3 Twitter/X Adapter (`/lib/ingestion/adapters/twitter.ts`)

```typescript
import { PlatformAdapter, SocialPost } from '../types';
import { getRateLimitConfig, withBackoff, paceDelay } from '../rate-limit';

interface TwitterTweet {
  id: string;
  text: string;
  author_id: string;
  created_at: string;
  public_metrics?: {
    retweet_count: number;
    reply_count: number;
    like_count: number;
    quote_count: number;
  };
  attachments?: {
    media_keys?: string[];
  };
}

interface TwitterUser {
  id: string;
  username: string;
  name: string;
}

interface TwitterMedia {
  media_key: string;
  type: string;
  url?: string;
  preview_image_url?: string;
}

interface TwitterSearchResponse {
  data?: TwitterTweet[];
  includes?: {
    users?: TwitterUser[];
    media?: TwitterMedia[];
  };
  meta?: {
    next_token?: string;
    result_count: number;
  };
}

export class TwitterAdapter implements PlatformAdapter {
  readonly platformName = 'Twitter/X';
  readonly platformSlug = 'twitter';

  private readonly bearerToken: string;
  private readonly baseUrl = 'https://api.twitter.com/2';

  constructor() {
    const token = process.env.TWITTER_BEARER_TOKEN;
    if (!token) throw new Error('TWITTER_BEARER_TOKEN is not set');
    this.bearerToken = token;
  }

  async fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<TwitterSearchResponse[]> {
    const config = getRateLimitConfig(this.platformSlug);
    const query = keywords.map((k) => `"${k}"`).join(' OR ') + ' -is:retweet lang:en';
    const sinceId = since.toISOString();
    const responses: TwitterSearchResponse[] = [];
    let nextToken: string | undefined;
    let totalFetched = 0;

    while (totalFetched < maxResults) {
      const batchSize = Math.min(100, maxResults - totalFetched); // Twitter max per page = 100
      const params = new URLSearchParams({
        query,
        'tweet.fields': 'created_at,public_metrics,attachments',
        'user.fields': 'username,name',
        'media.fields': 'url,preview_image_url,type',
        expansions: 'author_id,attachments.media_keys',
        max_results: String(batchSize),
        start_time: sinceId,
      });

      if (nextToken) params.set('next_token', nextToken);

      const response = await withBackoff(async () => {
        const res = await fetch(`${this.baseUrl}/tweets/search/recent?${params}`, {
          headers: { Authorization: `Bearer ${this.bearerToken}` },
        });
        if (!res.ok) {
          const err = new Error(`Twitter API ${res.status}: ${res.statusText}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<TwitterSearchResponse>;
      }, config);

      responses.push(response);
      totalFetched += response.meta?.result_count ?? 0;
      nextToken = response.meta?.next_token;

      if (!nextToken) break;
      await paceDelay(config);
    }

    return responses;
  }

  normalizePosts(rawResponses: TwitterSearchResponse[]): SocialPost[] {
    const posts: SocialPost[] = [];

    for (const response of rawResponses) {
      if (!response.data) continue;

      const userMap = new Map<string, TwitterUser>();
      for (const user of response.includes?.users ?? []) {
        userMap.set(user.id, user);
      }

      const mediaMap = new Map<string, TwitterMedia>();
      for (const media of response.includes?.media ?? []) {
        mediaMap.set(media.media_key, media);
      }

      for (const tweet of response.data) {
        const user = userMap.get(tweet.author_id);
        const mediaKey = tweet.attachments?.media_keys?.[0];
        const media = mediaKey ? mediaMap.get(mediaKey) : undefined;

        posts.push({
          externalId: tweet.id,
          platformSlug: this.platformSlug,
          authorHandle: user?.username ?? 'unknown',
          authorName: user?.name ?? user?.username ?? 'Unknown',
          content: tweet.text,
          mediaUrl: media?.url ?? media?.preview_image_url ?? null,
          postUrl: `https://x.com/${user?.username ?? 'i'}/status/${tweet.id}`,
          postedAt: new Date(tweet.created_at),
          metadata: {
            publicMetrics: tweet.public_metrics ?? {},
          },
        });
      }
    }

    return posts;
  }
}
```

### 1.4 Instagram Adapter (`/lib/ingestion/adapters/instagram.ts`)

```typescript
import { PlatformAdapter, SocialPost } from '../types';
import { getRateLimitConfig, withBackoff, paceDelay } from '../rate-limit';

/**
 * Instagram Graph API adapter.
 *
 * Authentication: Uses a long-lived Page/Business access token stored
 * in INSTAGRAM_ACCESS_TOKEN. The token must have `instagram_basic`,
 * `instagram_manage_comments`, and `pages_read_engagement` permissions.
 *
 * Strategy:
 * 1. Look up hashtag IDs for each keyword via GET /ig_hashtag_search
 * 2. Fetch recent media for each hashtag via GET /{hashtag-id}/recent_media
 * 3. Also fetch mentions on the business account via GET /{ig-user-id}/tags
 */

interface IGMedia {
  id: string;
  caption?: string;
  media_type: string;
  media_url?: string;
  permalink: string;
  timestamp: string;
  username: string;
  like_count?: number;
  comments_count?: number;
}

interface IGHashtagSearchResponse {
  data: { id: string }[];
}

interface IGMediaListResponse {
  data: IGMedia[];
  paging?: { cursors: { after: string }; next?: string };
}

export class InstagramAdapter implements PlatformAdapter {
  readonly platformName = 'Instagram';
  readonly platformSlug = 'instagram';

  private readonly accessToken: string;
  private readonly igUserId: string;
  private readonly baseUrl = 'https://graph.facebook.com/v19.0';

  constructor() {
    const token = process.env.INSTAGRAM_ACCESS_TOKEN;
    if (!token) throw new Error('INSTAGRAM_ACCESS_TOKEN is not set');
    this.accessToken = token;

    const userId = process.env.INSTAGRAM_BUSINESS_ACCOUNT_ID;
    if (!userId) throw new Error('INSTAGRAM_BUSINESS_ACCOUNT_ID is not set');
    this.igUserId = userId;
  }

  async fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<IGMedia[]> {
    const config = getRateLimitConfig(this.platformSlug);
    const allMedia: IGMedia[] = [];

    // For each keyword, search the hashtag endpoint
    for (const keyword of keywords) {
      const cleanTag = keyword.replace(/[^a-zA-Z0-9]/g, '').toLowerCase();

      // Step 1: resolve hashtag ID
      const hashtagRes = await withBackoff(async () => {
        const res = await fetch(
          `${this.baseUrl}/ig_hashtag_search?q=${cleanTag}&user_id=${this.igUserId}&access_token=${this.accessToken}`,
        );
        if (!res.ok) {
          const err = new Error(`Instagram API ${res.status}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<IGHashtagSearchResponse>;
      }, config);
      await paceDelay(config);

      const hashtagId = hashtagRes.data?.[0]?.id;
      if (!hashtagId) continue;

      // Step 2: fetch recent media for that hashtag
      let nextUrl: string | null =
        `${this.baseUrl}/${hashtagId}/recent_media?user_id=${this.igUserId}&fields=id,caption,media_type,media_url,permalink,timestamp,username,like_count,comments_count&limit=50&access_token=${this.accessToken}`;

      while (nextUrl && allMedia.length < maxResults) {
        const mediaRes = await withBackoff(async () => {
          const res = await fetch(nextUrl!);
          if (!res.ok) {
            const err = new Error(`Instagram API ${res.status}`) as Error & { status: number };
            err.status = res.status;
            throw err;
          }
          return res.json() as Promise<IGMediaListResponse>;
        }, config);

        for (const item of mediaRes.data) {
          // Skip posts older than `since`
          if (new Date(item.timestamp) < since) continue;
          allMedia.push(item);
        }

        nextUrl = mediaRes.paging?.next ?? null;
        await paceDelay(config);
      }
    }

    return allMedia.slice(0, maxResults);
  }

  normalizePosts(rawPosts: IGMedia[]): SocialPost[] {
    return rawPosts.map((item) => ({
      externalId: item.id,
      platformSlug: this.platformSlug,
      authorHandle: item.username,
      authorName: item.username,
      content: item.caption ?? '',
      mediaUrl: item.media_url ?? null,
      postUrl: item.permalink,
      postedAt: new Date(item.timestamp),
      metadata: {
        mediaType: item.media_type,
        likeCount: item.like_count ?? 0,
        commentsCount: item.comments_count ?? 0,
      },
    }));
  }
}
```

### 1.5 Facebook Adapter (`/lib/ingestion/adapters/facebook.ts`)

```typescript
import { PlatformAdapter, SocialPost } from '../types';
import { getRateLimitConfig, withBackoff, paceDelay } from '../rate-limit';

/**
 * Facebook Graph API adapter.
 *
 * Authentication: Uses a Page Access Token stored in FACEBOOK_ACCESS_TOKEN.
 * The token needs `pages_read_engagement` and `pages_read_user_content` permissions.
 *
 * Strategy:
 * 1. Fetch posts on the Odido brand page that mention keywords
 * 2. Fetch tagged posts (posts where the page is mentioned)
 * 3. Optionally search public posts via the /search endpoint (limited availability)
 */

interface FBPost {
  id: string;
  message?: string;
  from?: { id: string; name: string };
  full_picture?: string;
  permalink_url: string;
  created_time: string;
  shares?: { count: number };
  reactions?: { summary: { total_count: number } };
  comments?: { summary: { total_count: number } };
}

interface FBFeedResponse {
  data: FBPost[];
  paging?: { cursors: { after: string }; next?: string };
}

export class FacebookAdapter implements PlatformAdapter {
  readonly platformName = 'Facebook';
  readonly platformSlug = 'facebook';

  private readonly accessToken: string;
  private readonly pageId: string;
  private readonly baseUrl = 'https://graph.facebook.com/v19.0';

  constructor() {
    const token = process.env.FACEBOOK_ACCESS_TOKEN;
    if (!token) throw new Error('FACEBOOK_ACCESS_TOKEN is not set');
    this.accessToken = token;

    const pageId = process.env.FACEBOOK_PAGE_ID;
    if (!pageId) throw new Error('FACEBOOK_PAGE_ID is not set');
    this.pageId = pageId;
  }

  async fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<FBPost[]> {
    const config = getRateLimitConfig(this.platformSlug);
    const allPosts: FBPost[] = [];
    const sinceUnix = Math.floor(since.getTime() / 1000);

    // Fetch page feed (posts on the page + visitor posts)
    // Then filter client-side for keyword matches
    let nextUrl: string | null =
      `${this.baseUrl}/${this.pageId}/feed?fields=id,message,from,full_picture,permalink_url,created_time,shares,reactions.summary(true),comments.summary(true)&since=${sinceUnix}&limit=100&access_token=${this.accessToken}`;

    while (nextUrl && allPosts.length < maxResults) {
      const feedRes = await withBackoff(async () => {
        const res = await fetch(nextUrl!);
        if (!res.ok) {
          const err = new Error(`Facebook API ${res.status}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<FBFeedResponse>;
      }, config);

      for (const post of feedRes.data) {
        const text = (post.message ?? '').toLowerCase();
        const matchesKeyword = keywords.some((kw) => text.includes(kw.toLowerCase()));
        if (matchesKeyword) {
          allPosts.push(post);
        }
      }

      nextUrl = feedRes.paging?.next ?? null;
      await paceDelay(config);
    }

    // Also fetch posts the page is tagged in
    let taggedUrl: string | null =
      `${this.baseUrl}/${this.pageId}/tagged?fields=id,message,from,full_picture,permalink_url,created_time&since=${sinceUnix}&limit=100&access_token=${this.accessToken}`;

    while (taggedUrl && allPosts.length < maxResults) {
      const tagRes = await withBackoff(async () => {
        const res = await fetch(taggedUrl!);
        if (!res.ok) {
          const err = new Error(`Facebook API ${res.status}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<FBFeedResponse>;
      }, config);

      for (const post of tagRes.data) {
        if (!allPosts.some((p) => p.id === post.id)) {
          allPosts.push(post);
        }
      }

      taggedUrl = tagRes.paging?.next ?? null;
      await paceDelay(config);
    }

    return allPosts.slice(0, maxResults);
  }

  normalizePosts(rawPosts: FBPost[]): SocialPost[] {
    return rawPosts.map((post) => ({
      externalId: post.id,
      platformSlug: this.platformSlug,
      authorHandle: post.from?.id ?? 'unknown',
      authorName: post.from?.name ?? 'Unknown',
      content: post.message ?? '',
      mediaUrl: post.full_picture ?? null,
      postUrl: post.permalink_url,
      postedAt: new Date(post.created_time),
      metadata: {
        shares: post.shares?.count ?? 0,
        reactions: post.reactions?.summary?.total_count ?? 0,
        comments: post.comments?.summary?.total_count ?? 0,
      },
    }));
  }
}
```

### 1.6 TikTok Adapter (`/lib/ingestion/adapters/tiktok.ts`)

```typescript
import { PlatformAdapter, SocialPost } from '../types';
import { getRateLimitConfig, withBackoff, paceDelay } from '../rate-limit';

/**
 * TikTok Research API adapter.
 *
 * Authentication: Uses client key/secret for OAuth2 client credentials flow.
 * Env vars: TIKTOK_API_KEY (client key), TIKTOK_API_SECRET (client secret).
 *
 * Strategy:
 * 1. Obtain an access token via OAuth2 client_credentials grant
 * 2. Use POST /v2/research/video/query/ to search for videos by keyword
 */

interface TikTokVideo {
  id: string;
  video_description: string;
  create_time: number; // Unix timestamp
  author_name: string;
  author_unique_id: string; // handle (username without @)
  share_url: string;
  cover_image_url: string;
  like_count: number;
  comment_count: number;
  share_count: number;
  view_count: number;
}

interface TikTokSearchResponse {
  data: {
    videos: TikTokVideo[];
    cursor: number;
    has_more: boolean;
    search_id: string;
  };
}

export class TikTokAdapter implements PlatformAdapter {
  readonly platformName = 'TikTok';
  readonly platformSlug = 'tiktok';

  private readonly clientKey: string;
  private readonly clientSecret: string;
  private readonly baseUrl = 'https://open.tiktokapis.com';
  private accessToken: string | null = null;
  private tokenExpiresAt = 0;

  constructor() {
    const key = process.env.TIKTOK_API_KEY;
    if (!key) throw new Error('TIKTOK_API_KEY is not set');
    this.clientKey = key;

    const secret = process.env.TIKTOK_API_SECRET;
    if (!secret) throw new Error('TIKTOK_API_SECRET is not set');
    this.clientSecret = secret;
  }

  private async ensureAccessToken(): Promise<string> {
    if (this.accessToken && Date.now() < this.tokenExpiresAt) {
      return this.accessToken;
    }

    const res = await fetch(`${this.baseUrl}/v2/oauth/token/`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        client_key: this.clientKey,
        client_secret: this.clientSecret,
        grant_type: 'client_credentials',
      }),
    });

    if (!res.ok) throw new Error(`TikTok OAuth failed: ${res.status}`);
    const data = await res.json();
    this.accessToken = data.access_token;
    this.tokenExpiresAt = Date.now() + (data.expires_in - 60) * 1000;
    return this.accessToken!;
  }

  async fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<TikTokVideo[]> {
    const config = getRateLimitConfig(this.platformSlug);
    const token = await this.ensureAccessToken();
    const allVideos: TikTokVideo[] = [];
    let cursor = 0;
    let hasMore = true;

    const query = {
      and: keywords.map((kw) => ({
        operation: 'IN',
        field_name: 'keyword',
        field_values: [kw],
      })),
    };

    while (hasMore && allVideos.length < maxResults) {
      const body = {
        query,
        start_date: since.toISOString().split('T')[0], // YYYYMMDD
        end_date: new Date().toISOString().split('T')[0],
        max_count: Math.min(100, maxResults - allVideos.length),
        cursor,
        search_id: allVideos.length > 0 ? undefined : undefined, // TikTok provides this in response
      };

      const response = await withBackoff(async () => {
        const res = await fetch(`${this.baseUrl}/v2/research/video/query/`, {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${token}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(body),
        });
        if (!res.ok) {
          const err = new Error(`TikTok API ${res.status}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<TikTokSearchResponse>;
      }, config);

      allVideos.push(...response.data.videos);
      cursor = response.data.cursor;
      hasMore = response.data.has_more;

      await paceDelay(config);
    }

    return allVideos.slice(0, maxResults);
  }

  normalizePosts(rawPosts: TikTokVideo[]): SocialPost[] {
    return rawPosts.map((video) => ({
      externalId: video.id,
      platformSlug: this.platformSlug,
      authorHandle: video.author_unique_id,
      authorName: video.author_name,
      content: video.video_description,
      mediaUrl: video.cover_image_url ?? null,
      postUrl: video.share_url,
      postedAt: new Date(video.create_time * 1000),
      metadata: {
        likeCount: video.like_count,
        commentCount: video.comment_count,
        shareCount: video.share_count,
        viewCount: video.view_count,
      },
    }));
  }
}
```

### 1.7 Reddit Adapter (`/lib/ingestion/adapters/reddit.ts`)

```typescript
import { PlatformAdapter, SocialPost } from '../types';
import { getRateLimitConfig, withBackoff, paceDelay } from '../rate-limit';

/**
 * Reddit API adapter.
 *
 * Authentication: OAuth2 application-only (script type) flow.
 * Env vars: REDDIT_CLIENT_ID, REDDIT_CLIENT_SECRET.
 * User-Agent must follow Reddit API rules.
 *
 * Strategy:
 * 1. Obtain bearer token via client_credentials grant (basic auth with client_id:client_secret)
 * 2. Search /search.json?q=keyword&sort=new&t=day to find submissions
 * 3. Optionally scan comments in relevant subreddits
 */

interface RedditPost {
  kind: string;
  data: {
    id: string;
    name: string; // fullname e.g. t3_abc123
    author: string;
    title: string;
    selftext: string;
    url: string;
    permalink: string;
    thumbnail: string;
    created_utc: number;
    subreddit: string;
    score: number;
    num_comments: number;
    ups: number;
    downs: number;
  };
}

interface RedditSearchResponse {
  data: {
    children: RedditPost[];
    after: string | null;
  };
}

export class RedditAdapter implements PlatformAdapter {
  readonly platformName = 'Reddit';
  readonly platformSlug = 'reddit';

  private readonly clientId: string;
  private readonly clientSecret: string;
  private readonly userAgent = 'OdidoSense/1.0 (brand sentiment monitoring)';
  private accessToken: string | null = null;
  private tokenExpiresAt = 0;

  constructor() {
    const id = process.env.REDDIT_CLIENT_ID;
    if (!id) throw new Error('REDDIT_CLIENT_ID is not set');
    this.clientId = id;

    const secret = process.env.REDDIT_CLIENT_SECRET;
    if (!secret) throw new Error('REDDIT_CLIENT_SECRET is not set');
    this.clientSecret = secret;
  }

  private async ensureAccessToken(): Promise<string> {
    if (this.accessToken && Date.now() < this.tokenExpiresAt) {
      return this.accessToken;
    }

    const credentials = Buffer.from(`${this.clientId}:${this.clientSecret}`).toString('base64');

    const res = await fetch('https://www.reddit.com/api/v1/access_token', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${credentials}`,
        'Content-Type': 'application/x-www-form-urlencoded',
        'User-Agent': this.userAgent,
      },
      body: new URLSearchParams({ grant_type: 'client_credentials' }),
    });

    if (!res.ok) throw new Error(`Reddit OAuth failed: ${res.status}`);
    const data = await res.json();
    this.accessToken = data.access_token;
    this.tokenExpiresAt = Date.now() + (data.expires_in - 60) * 1000;
    return this.accessToken!;
  }

  async fetchPosts(
    keywords: string[],
    since: Date,
    maxResults: number,
  ): Promise<RedditPost[]> {
    const config = getRateLimitConfig(this.platformSlug);
    const token = await this.ensureAccessToken();
    const allPosts: RedditPost[] = [];
    const query = keywords.join(' OR ');
    let after: string | null = null;

    while (allPosts.length < maxResults) {
      const params = new URLSearchParams({
        q: query,
        sort: 'new',
        t: 'day',
        limit: String(Math.min(100, maxResults - allPosts.length)),
        restrict_sr: 'false',
        type: 'link', // submissions only (not comments)
      });
      if (after) params.set('after', after);

      const response = await withBackoff(async () => {
        const res = await fetch(`https://oauth.reddit.com/search?${params}`, {
          headers: {
            Authorization: `Bearer ${token}`,
            'User-Agent': this.userAgent,
          },
        });
        if (!res.ok) {
          const err = new Error(`Reddit API ${res.status}`) as Error & { status: number };
          err.status = res.status;
          throw err;
        }
        return res.json() as Promise<RedditSearchResponse>;
      }, config);

      const children = response.data.children;
      for (const child of children) {
        if (new Date(child.data.created_utc * 1000) >= since) {
          allPosts.push(child);
        }
      }

      after = response.data.after;
      if (!after || children.length === 0) break;
      await paceDelay(config);
    }

    return allPosts.slice(0, maxResults);
  }

  normalizePosts(rawPosts: RedditPost[]): SocialPost[] {
    return rawPosts.map((post) => {
      const d = post.data;
      // Reddit posts have a title + selftext; combine them for sentiment analysis
      const content = d.selftext
        ? `${d.title}\n\n${d.selftext}`
        : d.title;

      return {
        externalId: d.name, // fullname (t3_xxx) is globally unique
        platformSlug: this.platformSlug,
        authorHandle: d.author,
        authorName: d.author,
        content,
        mediaUrl: d.thumbnail && d.thumbnail.startsWith('http') ? d.thumbnail : null,
        postUrl: `https://www.reddit.com${d.permalink}`,
        postedAt: new Date(d.created_utc * 1000),
        metadata: {
          subreddit: d.subreddit,
          score: d.score,
          numComments: d.num_comments,
          ups: d.ups,
          downs: d.downs,
        },
      };
    });
  }
}
```

### 1.8 Adapter Registry (`/lib/ingestion/adapters/index.ts`)

```typescript
import { AdapterRegistry } from '../types';
import { TwitterAdapter } from './twitter';
import { InstagramAdapter } from './instagram';
import { FacebookAdapter } from './facebook';
import { TikTokAdapter } from './tiktok';
import { RedditAdapter } from './reddit';

/**
 * Lazily construct adapters only when needed, so missing env vars for
 * disabled platforms don't crash the entire application at import time.
 */
export function getAdapter(slug: string): PlatformAdapter {
  switch (slug) {
    case 'twitter':
      return new TwitterAdapter();
    case 'instagram':
      return new InstagramAdapter();
    case 'facebook':
      return new FacebookAdapter();
    case 'tiktok':
      return new TikTokAdapter();
    case 'reddit':
      return new RedditAdapter();
    default:
      throw new Error(`No adapter registered for platform slug: ${slug}`);
  }
}
```

### 1.9 Ingestion Server Action (`/lib/ingestion/ingest.ts`)

```typescript
'use server';

import { createClient } from '@/lib/supabase/server';
import { getAdapter } from './adapters';
import type { SocialPost, IngestionResult, IngestionError } from './types';

/**
 * Default: fetch posts from the last 2 hours to overlap with the 15-min cron window.
 * This overlap ensures we don't miss posts near the boundary.
 */
const DEFAULT_LOOKBACK_MS = 2 * 60 * 60 * 1000;
const DEFAULT_MAX_RESULTS = 500;

/**
 * Master ingestion server action.
 *
 * Called by the cron route for each enabled platform or manually from the admin UI.
 *
 * Flow:
 * 1. Look up platform row in DB (verify enabled, get config/keywords)
 * 2. Instantiate the platform adapter
 * 3. Fetch posts from the platform API
 * 4. Normalize into SocialPost[]
 * 5. Determine competitor_id for each post (null = Odido, matched = competitor FK)
 * 6. Upsert into `posts` table (skip duplicates via ON CONFLICT)
 * 7. Return IngestionResult summary
 */
export async function ingestPlatform(platformSlug: string): Promise<IngestionResult> {
  const supabase = await createClient();
  const errors: IngestionError[] = [];

  // 1. Load platform config
  const { data: platform, error: platformError } = await supabase
    .from('platforms')
    .select('id, name, slug, enabled, metadata')
    .eq('slug', platformSlug)
    .single();

  if (platformError || !platform) {
    return {
      platformSlug,
      fetched: 0,
      inserted: 0,
      duplicatesSkipped: 0,
      errors: [{ externalId: null, message: `Platform not found: ${platformSlug}`, timestamp: new Date() }],
    };
  }

  if (!platform.enabled) {
    return {
      platformSlug,
      fetched: 0,
      inserted: 0,
      duplicatesSkipped: 0,
      errors: [{ externalId: null, message: `Platform disabled: ${platformSlug}`, timestamp: new Date() }],
    };
  }

  // Extract search keywords from platform metadata
  const metadata = (platform.metadata ?? {}) as {
    keywords?: string[];
    handles?: string[];
    hashtags?: string[];
  };
  const keywords = [
    ...(metadata.keywords ?? ['Odido']),
    ...(metadata.handles ?? []),
    ...(metadata.hashtags ?? []),
  ];

  // 2. Load competitors (for matching)
  const { data: competitors } = await supabase
    .from('competitors')
    .select('id, keywords')
    .eq('enabled', true);

  const competitorMap = new Map<string, string>();
  for (const comp of competitors ?? []) {
    for (const kw of comp.keywords ?? []) {
      competitorMap.set(kw.toLowerCase(), comp.id);
    }
  }

  // 3. Fetch & normalize
  const adapter = getAdapter(platformSlug);
  const since = new Date(Date.now() - DEFAULT_LOOKBACK_MS);
  let rawPosts: unknown[];

  try {
    rawPosts = await adapter.fetchPosts(keywords, since, DEFAULT_MAX_RESULTS);
  } catch (err) {
    return {
      platformSlug,
      fetched: 0,
      inserted: 0,
      duplicatesSkipped: 0,
      errors: [{
        externalId: null,
        message: `Fetch failed: ${err instanceof Error ? err.message : String(err)}`,
        timestamp: new Date(),
      }],
    };
  }

  const normalizedPosts: SocialPost[] = adapter.normalizePosts(rawPosts);
  const fetched = normalizedPosts.length;
  let inserted = 0;
  let duplicatesSkipped = 0;

  // 4. Upsert in batches of 50
  const BATCH_SIZE = 50;
  for (let i = 0; i < normalizedPosts.length; i += BATCH_SIZE) {
    const batch = normalizedPosts.slice(i, i + BATCH_SIZE);

    const rows = batch.map((post) => {
      // Determine competitor_id by checking if content matches any competitor keyword
      let competitorId: string | null = null;
      const lowerContent = post.content.toLowerCase();
      for (const [keyword, compId] of competitorMap) {
        if (lowerContent.includes(keyword)) {
          competitorId = compId;
          break;
        }
      }

      return {
        platform_id: platform.id,
        external_id: post.externalId,
        author_handle: post.authorHandle,
        author_name: post.authorName,
        content: post.content,
        media_url: post.mediaUrl,
        post_url: post.postUrl,
        posted_at: post.postedAt.toISOString(),
        ingested_at: new Date().toISOString(),
        metadata: post.metadata,
        competitor_id: competitorId,
      };
    });

    const { data: upsertData, error: upsertError } = await supabase
      .from('posts')
      .upsert(rows, {
        onConflict: 'platform_id,external_id',
        ignoreDuplicates: true,
      })
      .select('id');

    if (upsertError) {
      errors.push({
        externalId: null,
        message: `Batch upsert error: ${upsertError.message}`,
        timestamp: new Date(),
      });
    } else {
      inserted += upsertData?.length ?? 0;
    }
  }

  duplicatesSkipped = fetched - inserted;

  return {
    platformSlug,
    fetched,
    inserted,
    duplicatesSkipped,
    errors,
  };
}

/**
 * Run ingestion for all enabled platforms sequentially.
 * Called by the cron route.
 */
export async function ingestAllPlatforms(): Promise<IngestionResult[]> {
  const supabase = await createClient();

  const { data: platforms } = await supabase
    .from('platforms')
    .select('slug')
    .eq('enabled', true);

  const results: IngestionResult[] = [];

  for (const platform of platforms ?? []) {
    const result = await ingestPlatform(platform.slug);
    results.push(result);
  }

  return results;
}
```

---

## 2. AI Analysis Pipeline

**Files:** `/lib/analysis/sentiment.ts`

### 2.1 Claude API Integration Design

We use the Anthropic TypeScript SDK (`@anthropic-ai/sdk`) with the `claude-sonnet-4-20250514` model for cost-effective batch processing. Each API call processes a batch of posts to amortize the system prompt across multiple classifications.

**Cost estimation:**

| Component             | Tokens   |
|-----------------------|----------|
| System prompt         | ~400     |
| Per-post user content | ~100-200 |
| Per-post response     | ~80      |
| Batch of 10 posts     | ~400 + 10*150 + 10*80 = ~2,700 input + ~800 output |
| Estimated cost per batch (Sonnet) | ~$0.01 input + $0.004 output = ~$0.014 |
| 500 posts / cron run  | ~50 batches = ~$0.70 per full run |

### 2.2 Core Types

```typescript
export interface SentimentResult {
  sentiment: 'positive' | 'neutral' | 'negative';
  confidence: number; // 0.0 to 1.0
  topics: string[];   // up to 5 topic tags
}

export interface BatchSentimentResult {
  postId: string;
  result: SentimentResult;
}

export interface AnalysisRunSummary {
  totalProcessed: number;
  positive: number;
  neutral: number;
  negative: number;
  errors: number;
}
```

### 2.3 Sentiment Classification Prompt

```typescript
const SENTIMENT_SYSTEM_PROMPT = `You are a brand sentiment analyst for Odido, a Dutch telecommunications company. Your job is to classify social media posts about Odido (and its competitors) by sentiment and extract topic tags.

For each post you receive, you must return a JSON object with:
1. "sentiment": exactly one of "positive", "neutral", or "negative"
2. "confidence": a float between 0.0 and 1.0 indicating how certain you are
3. "topics": an array of 1-5 short topic tags (lowercase, no hashtags) that describe what the post is about

Classification guidelines:
- POSITIVE: The author expresses satisfaction, praise, recommendation, or happiness about the brand/service. Includes posts about good network coverage, helpful customer service, competitive pricing, successful plan changes, etc.
- NEGATIVE: The author expresses frustration, complaint, anger, or disappointment. Includes posts about network outages, billing problems, poor customer service, slow speeds, contract issues, etc.
- NEUTRAL: The author is asking a question, sharing factual information, making a comparison without strong emotion, or the sentiment is genuinely ambiguous.

Confidence guidelines:
- 0.9-1.0: Very clear sentiment with obvious emotional language
- 0.7-0.89: Clear sentiment but moderate language
- 0.5-0.69: Leaning one way but could be interpreted differently
- Below 0.5: Should not occur; if you are this uncertain, classify as "neutral" with higher confidence

Topic tag guidelines:
- Use short, descriptive lowercase phrases: "network coverage", "billing", "customer service", "pricing", "5g", "app", "contract", "porting", "speed", "outage", etc.
- Be specific but not overly granular
- Always include at least 1 topic

You will receive posts in a numbered list. Return a JSON array with one object per post, in the same order.`;
```

### 2.4 `classifyPost` and `classifyBatch` Functions

```typescript
import Anthropic from '@anthropic-ai/sdk';

const anthropic = new Anthropic({
  apiKey: process.env.ANTHROPIC_API_KEY!,
});

const MODEL = 'claude-sonnet-4-20250514';
const BATCH_SIZE = 10; // Posts per API call -- balances cost vs. latency
const MAX_CONTENT_LENGTH = 500; // Truncate long posts to save tokens

/**
 * Classify a single post. Wraps classifyBatch for convenience.
 */
export async function classifyPost(content: string): Promise<SentimentResult> {
  const results = await classifyBatch([{ id: 'single', content }]);
  return results[0].result;
}

/**
 * Classify a batch of posts in a single Claude API call.
 *
 * @param posts - Array of { id, content } objects
 * @returns Array of BatchSentimentResult in the same order
 */
export async function classifyBatch(
  posts: { id: string; content: string }[],
): Promise<BatchSentimentResult[]> {
  // Build the numbered list of posts
  const numberedPosts = posts
    .map((p, i) => {
      const truncated = p.content.length > MAX_CONTENT_LENGTH
        ? p.content.slice(0, MAX_CONTENT_LENGTH) + '...'
        : p.content;
      return `${i + 1}. [Post ID: ${p.id}]\n${truncated}`;
    })
    .join('\n\n');

  const userPrompt = `Analyze the following ${posts.length} social media post(s) about Odido or telecom services. Return a JSON array with one object per post.

${numberedPosts}

Return ONLY valid JSON (no markdown fences, no explanation). Example format:
[
  { "sentiment": "negative", "confidence": 0.92, "topics": ["network outage", "customer service"] },
  { "sentiment": "positive", "confidence": 0.85, "topics": ["pricing", "5g"] }
]`;

  const response = await anthropic.messages.create({
    model: MODEL,
    max_tokens: 1024,
    system: SENTIMENT_SYSTEM_PROMPT,
    messages: [{ role: 'user', content: userPrompt }],
  });

  // Extract text from response
  const textBlock = response.content.find((block) => block.type === 'text');
  if (!textBlock || textBlock.type !== 'text') {
    throw new Error('No text in Claude response');
  }

  // Parse JSON -- Claude should return a clean JSON array
  let parsed: Array<{ sentiment: string; confidence: number; topics: string[] }>;
  try {
    parsed = JSON.parse(textBlock.text);
  } catch {
    // Attempt to extract JSON from markdown fences if Claude wrapped it
    const jsonMatch = textBlock.text.match(/\[[\s\S]*\]/);
    if (!jsonMatch) throw new Error('Failed to parse sentiment JSON from Claude response');
    parsed = JSON.parse(jsonMatch[0]);
  }

  // Validate and map back to post IDs
  return posts.map((post, i) => {
    const raw = parsed[i];
    const sentiment = ['positive', 'neutral', 'negative'].includes(raw?.sentiment)
      ? (raw.sentiment as 'positive' | 'neutral' | 'negative')
      : 'neutral';
    const confidence = typeof raw?.confidence === 'number'
      ? Math.max(0, Math.min(1, raw.confidence))
      : 0.5;
    const topics = Array.isArray(raw?.topics)
      ? raw.topics.filter((t: unknown) => typeof t === 'string').slice(0, 5)
      : [];

    return {
      postId: post.id,
      result: { sentiment, confidence, topics },
    };
  });
}
```

### 2.5 `analyzeUnprocessedPosts` Server Action

```typescript
'use server';

import { createClient } from '@/lib/supabase/server';
import { classifyBatch, type AnalysisRunSummary } from './sentiment';

const BATCH_SIZE = 10;
const MAX_POSTS_PER_RUN = 200; // Safety cap per cron invocation

/**
 * Fetch posts that have no corresponding sentiment_scores row and
 * process them through the AI classification pipeline.
 *
 * Flow:
 * 1. SELECT posts LEFT JOIN sentiment_scores WHERE sentiment_scores.id IS NULL
 * 2. Process in batches of BATCH_SIZE
 * 3. For each batch result:
 *    a. INSERT into sentiment_scores
 *    b. UPSERT topics into topics table
 *    c. INSERT post_topics join rows
 * 4. Return summary
 */
export async function analyzeUnprocessedPosts(): Promise<AnalysisRunSummary> {
  const supabase = await createClient();

  // 1. Find unprocessed posts
  const { data: unprocessed, error } = await supabase
    .from('posts')
    .select('id, content')
    .not('id', 'in', supabase.from('sentiment_scores').select('post_id'))
    .order('ingested_at', { ascending: true })
    .limit(MAX_POSTS_PER_RUN);

  // Alternative query approach if the above subquery is not supported:
  // Use a raw SQL RPC call:
  // const { data: unprocessed } = await supabase.rpc('get_unprocessed_posts', { max_count: MAX_POSTS_PER_RUN });

  if (error || !unprocessed || unprocessed.length === 0) {
    return { totalProcessed: 0, positive: 0, neutral: 0, negative: 0, errors: 0 };
  }

  const summary: AnalysisRunSummary = {
    totalProcessed: 0,
    positive: 0,
    neutral: 0,
    negative: 0,
    errors: 0,
  };

  // 2. Process in batches
  for (let i = 0; i < unprocessed.length; i += BATCH_SIZE) {
    const batch = unprocessed.slice(i, i + BATCH_SIZE);

    try {
      const results = await classifyBatch(
        batch.map((p) => ({ id: p.id, content: p.content })),
      );

      for (const { postId, result } of results) {
        // 3a. Insert sentiment score
        const { error: sentError } = await supabase.from('sentiment_scores').insert({
          post_id: postId,
          sentiment: result.sentiment,
          confidence: result.confidence,
          model_version: 'claude-sonnet-4-20250514',
          analyzed_at: new Date().toISOString(),
        });

        if (sentError) {
          summary.errors++;
          continue;
        }

        summary.totalProcessed++;
        summary[result.sentiment]++;

        // 3b. Upsert topics and create join rows
        for (const topicName of result.topics) {
          const slug = topicName.toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-]/g, '');

          // Upsert topic (ignore if exists)
          const { data: topic } = await supabase
            .from('topics')
            .upsert({ name: topicName, slug }, { onConflict: 'slug' })
            .select('id')
            .single();

          if (topic) {
            // Insert post_topics join row (ignore duplicate)
            await supabase
              .from('post_topics')
              .upsert(
                { post_id: postId, topic_id: topic.id },
                { onConflict: 'post_id,topic_id', ignoreDuplicates: true },
              );
          }
        }
      }
    } catch (err) {
      console.error(`Batch analysis failed for posts ${i}-${i + BATCH_SIZE}:`, err);
      summary.errors += batch.length;
    }
  }

  return summary;
}
```

### 2.6 Recommended Supabase RPC for Unprocessed Posts

If the Supabase JS client does not support the subquery filter natively, create a Postgres function:

```sql
-- Migration: create function get_unprocessed_posts
CREATE OR REPLACE FUNCTION get_unprocessed_posts(max_count integer DEFAULT 200)
RETURNS TABLE(id uuid, content text) AS $$
BEGIN
  RETURN QUERY
    SELECT p.id, p.content
    FROM posts p
    LEFT JOIN sentiment_scores ss ON ss.post_id = p.id
    WHERE ss.id IS NULL
    ORDER BY p.ingested_at ASC
    LIMIT max_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

---

## 3. Alert Engine

**Files:** `/lib/alerts/evaluate.ts`, `/lib/alerts/notify.ts`

### 3.1 Alert Metric Types

```typescript
/**
 * Metrics that alert rules can monitor.
 * These correspond to the `metric` enum in the `alert_rules` table.
 */
export type AlertMetric =
  | 'negative_percentage'   // % of posts classified as negative in window
  | 'positive_percentage'   // % of posts classified as positive in window
  | 'volume_spike'          // total post volume compared to rolling average
  | 'negative_count'        // absolute number of negative posts in window
  | 'avg_confidence';       // average confidence score (low = model uncertainty)

export type ComparisonOperator = 'gt' | 'lt' | 'eq';

export interface AlertRule {
  id: string;
  name: string;
  metric: AlertMetric;
  threshold: number;
  comparison: ComparisonOperator;
  window_minutes: number;
  enabled: boolean;
  notify_email: string | null;
  notify_webhook: string | null;
  created_at: string;
}

export interface AlertInstance {
  id: string;
  alert_rule_id: string;
  triggered_at: string;
  metric_value: number;
  resolved_at: string | null;
  acknowledged_by: string | null;
}
```

### 3.2 `evaluateAlertRules()` Function Design

```typescript
'use server';

import { createClient } from '@/lib/supabase/server';
import { sendAlertNotification } from './notify';
import type { AlertRule, AlertMetric, ComparisonOperator } from './types';

/**
 * Evaluate all enabled alert rules against current metrics.
 *
 * Flow:
 * ┌─────────────────────┐
 * │ Load enabled rules   │
 * └──────────┬──────────┘
 *            │
 *    ┌───────▼───────┐
 *    │ For each rule  │◄──────────────────────────────┐
 *    └───────┬───────┘                                │
 *            │                                        │
 *   ┌────────▼────────┐                               │
 *   │ Calculate metric │                              │
 *   │ for time window  │                              │
 *   └────────┬────────┘                               │
 *            │                                        │
 *   ┌────────▼────────┐    No                         │
 *   │ Threshold        ├────────────────────────────► │
 *   │ breached?        │                              │
 *   └────────┬────────┘                               │
 *            │ Yes                                    │
 *   ┌────────▼────────┐    Yes (within 1hr window)    │
 *   │ Already alerted? ├────────────────────────────► │
 *   │ (dedup check)    │                              │
 *   └────────┬────────┘                               │
 *            │ No                                     │
 *   ┌────────▼────────┐                               │
 *   │ Create alert     │                              │
 *   │ instance         │                              │
 *   └────────┬────────┘                               │
 *            │                                        │
 *   ┌────────▼────────┐                               │
 *   │ Send             │                              │
 *   │ notifications    ├─────────────────────────────►│
 *   └─────────────────┘
 *
 * @returns Number of alerts triggered in this evaluation run
 */
export async function evaluateAlertRules(): Promise<{
  evaluated: number;
  triggered: number;
  errors: string[];
}> {
  const supabase = await createClient();
  const errors: string[] = [];

  // 1. Load all enabled rules
  const { data: rules, error: rulesError } = await supabase
    .from('alert_rules')
    .select('*')
    .eq('enabled', true);

  if (rulesError || !rules) {
    return { evaluated: 0, triggered: 0, errors: [rulesError?.message ?? 'Failed to load rules'] };
  }

  let triggered = 0;

  for (const rule of rules as AlertRule[]) {
    try {
      // 2. Calculate the metric value for this rule's time window
      const metricValue = await calculateMetric(supabase, rule.metric, rule.window_minutes);

      // 3. Check if threshold is breached
      const breached = compareValue(metricValue, rule.comparison, rule.threshold);

      if (!breached) continue;

      // 4. Deduplication: check if we already fired this rule in the last hour
      const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
      const { data: recentAlerts } = await supabase
        .from('alert_instances')
        .select('id')
        .eq('alert_rule_id', rule.id)
        .gte('triggered_at', oneHourAgo)
        .limit(1);

      if (recentAlerts && recentAlerts.length > 0) {
        // Already alerted recently -- skip to avoid spam
        continue;
      }

      // 5. Create alert instance
      const { data: instance, error: insertError } = await supabase
        .from('alert_instances')
        .insert({
          alert_rule_id: rule.id,
          triggered_at: new Date().toISOString(),
          metric_value: metricValue,
        })
        .select()
        .single();

      if (insertError || !instance) {
        errors.push(`Failed to create alert instance for rule ${rule.id}: ${insertError?.message}`);
        continue;
      }

      // 6. Send notifications
      await sendAlertNotification(instance, rule);
      triggered++;
    } catch (err) {
      errors.push(`Error evaluating rule ${rule.id}: ${err instanceof Error ? err.message : String(err)}`);
    }
  }

  return { evaluated: rules.length, triggered, errors };
}

/**
 * Calculate the current value of a metric within a time window.
 */
async function calculateMetric(
  supabase: ReturnType<typeof createClient> extends Promise<infer T> ? T : never,
  metric: AlertMetric,
  windowMinutes: number,
): Promise<number> {
  const windowStart = new Date(Date.now() - windowMinutes * 60 * 1000).toISOString();

  switch (metric) {
    case 'negative_percentage':
    case 'positive_percentage': {
      const targetSentiment = metric === 'negative_percentage' ? 'negative' : 'positive';

      const { count: totalCount } = await supabase
        .from('sentiment_scores')
        .select('*', { count: 'exact', head: true })
        .gte('analyzed_at', windowStart);

      const { count: targetCount } = await supabase
        .from('sentiment_scores')
        .select('*', { count: 'exact', head: true })
        .gte('analyzed_at', windowStart)
        .eq('sentiment', targetSentiment);

      if (!totalCount || totalCount === 0) return 0;
      return ((targetCount ?? 0) / totalCount) * 100;
    }

    case 'negative_count': {
      const { count } = await supabase
        .from('sentiment_scores')
        .select('*', { count: 'exact', head: true })
        .gte('analyzed_at', windowStart)
        .eq('sentiment', 'negative');

      return count ?? 0;
    }

    case 'volume_spike': {
      // Compare current window volume to the rolling average of the same window
      // over the past 7 occurrences of that window length
      const { count: currentCount } = await supabase
        .from('posts')
        .select('*', { count: 'exact', head: true })
        .gte('ingested_at', windowStart);

      // Calculate average for the past 7 equivalent windows
      const historicalWindowMs = windowMinutes * 60 * 1000;
      let totalHistorical = 0;
      const periods = 7;

      for (let i = 1; i <= periods; i++) {
        const start = new Date(Date.now() - historicalWindowMs * (i + 1)).toISOString();
        const end = new Date(Date.now() - historicalWindowMs * i).toISOString();

        const { count } = await supabase
          .from('posts')
          .select('*', { count: 'exact', head: true })
          .gte('ingested_at', start)
          .lte('ingested_at', end);

        totalHistorical += count ?? 0;
      }

      const average = totalHistorical / periods;
      if (average === 0) return currentCount ?? 0;

      // Return as percentage above average (e.g., 150 means 50% spike)
      return ((currentCount ?? 0) / average) * 100;
    }

    case 'avg_confidence': {
      const { data } = await supabase
        .from('sentiment_scores')
        .select('confidence')
        .gte('analyzed_at', windowStart);

      if (!data || data.length === 0) return 1.0;
      const sum = data.reduce((acc, row) => acc + row.confidence, 0);
      return sum / data.length;
    }

    default:
      return 0;
  }
}

function compareValue(value: number, operator: ComparisonOperator, threshold: number): boolean {
  switch (operator) {
    case 'gt': return value > threshold;
    case 'lt': return value < threshold;
    case 'eq': return Math.abs(value - threshold) < 0.01;
    default: return false;
  }
}
```

### 3.3 Notification Dispatch (`/lib/alerts/notify.ts`)

```typescript
import { Resend } from 'resend';
import type { AlertRule, AlertInstance } from './types';

const resend = new Resend(process.env.RESEND_API_KEY);

/**
 * Send notifications for a triggered alert via all configured channels.
 */
export async function sendAlertNotification(
  instance: AlertInstance,
  rule: AlertRule,
): Promise<void> {
  const promises: Promise<void>[] = [];

  if (rule.notify_email) {
    promises.push(sendEmailNotification(instance, rule));
  }

  if (rule.notify_webhook) {
    promises.push(sendWebhookNotification(instance, rule));
  }

  await Promise.allSettled(promises);
}

/**
 * Send alert notification email via Resend.
 */
async function sendEmailNotification(
  instance: AlertInstance,
  rule: AlertRule,
): Promise<void> {
  if (!rule.notify_email) return;

  const subject = `[Odido Sense Alert] ${rule.name} - ${rule.metric} threshold breached`;

  const html = `
    <div style="font-family: sans-serif; max-width: 600px;">
      <h2 style="color: #dc2626;">Alert Triggered: ${rule.name}</h2>
      <table style="width: 100%; border-collapse: collapse;">
        <tr>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb; font-weight: bold;">Metric</td>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb;">${rule.metric}</td>
        </tr>
        <tr>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb; font-weight: bold;">Current Value</td>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb;">${instance.metric_value.toFixed(2)}</td>
        </tr>
        <tr>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb; font-weight: bold;">Threshold</td>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb;">${rule.comparison} ${rule.threshold}</td>
        </tr>
        <tr>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb; font-weight: bold;">Time Window</td>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb;">${rule.window_minutes} minutes</td>
        </tr>
        <tr>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb; font-weight: bold;">Triggered At</td>
          <td style="padding: 8px; border-bottom: 1px solid #e5e7eb;">${new Date(instance.triggered_at).toLocaleString()}</td>
        </tr>
      </table>
      <p style="margin-top: 16px;">
        <a href="${process.env.NEXT_PUBLIC_APP_URL}/alerts" style="background-color: #2563eb; color: white; padding: 10px 20px; text-decoration: none; border-radius: 6px;">View in Odido Sense</a>
      </p>
    </div>
  `;

  await resend.emails.send({
    from: 'Odido Sense <alerts@odidosense.com>',
    to: rule.notify_email.split(',').map((e) => e.trim()),
    subject,
    html,
  });
}

/**
 * Send alert notification via webhook POST.
 */
async function sendWebhookNotification(
  instance: AlertInstance,
  rule: AlertRule,
): Promise<void> {
  if (!rule.notify_webhook) return;

  const payload = {
    event: 'alert.triggered',
    alert: {
      rule_id: rule.id,
      rule_name: rule.name,
      metric: rule.metric,
      threshold: rule.threshold,
      comparison: rule.comparison,
      window_minutes: rule.window_minutes,
    },
    instance: {
      id: instance.id,
      metric_value: instance.metric_value,
      triggered_at: instance.triggered_at,
    },
    timestamp: new Date().toISOString(),
  };

  const response = await fetch(rule.notify_webhook, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Odido-Sense-Event': 'alert.triggered',
    },
    body: JSON.stringify(payload),
  });

  if (!response.ok) {
    console.error(`Webhook notification failed for rule ${rule.id}: ${response.status} ${response.statusText}`);
  }
}
```

---

## 4. AI Insights Engine

**File:** `/lib/analysis/insights.ts`

### 4.1 `generateInsights()` Function Design

```typescript
'use server';

import Anthropic from '@anthropic-ai/sdk';
import { createClient } from '@/lib/supabase/server';

const anthropic = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY! });
const MODEL = 'claude-sonnet-4-20250514';

export interface Insight {
  content: string;
  category: 'trend' | 'anomaly' | 'opportunity' | 'risk';
  severity: 'info' | 'warning' | 'critical';
}

interface InsightGenerationResult {
  insights: Insight[];
  reportId: string | null;
}

/**
 * Generate AI-powered insights for a given time period.
 *
 * Data aggregation strategy:
 * 1. Overall sentiment distribution (counts + percentages)
 * 2. Sentiment distribution per platform
 * 3. Top 10 topics with sentiment breakdown
 * 4. Day-over-day sentiment trend (for the period)
 * 5. Volume changes vs. prior equivalent period
 * 6. Top 5 most-engaged negative posts
 * 7. Competitor comparison summary (if data exists)
 *
 * All of this is serialized into a structured prompt for Claude, which then
 * produces 3-5 actionable insights.
 */
export async function generateInsights(
  periodStart: Date,
  periodEnd: Date,
  reportId?: string,
): Promise<InsightGenerationResult> {
  const supabase = await createClient();

  // ── Aggregate data ─────────────────────────────────────────────

  const startISO = periodStart.toISOString();
  const endISO = periodEnd.toISOString();
  const periodLengthMs = periodEnd.getTime() - periodStart.getTime();
  const priorStart = new Date(periodStart.getTime() - periodLengthMs).toISOString();
  const priorEnd = startISO;

  // 1. Overall sentiment counts
  const { data: sentimentCounts } = await supabase.rpc('get_sentiment_counts', {
    start_date: startISO,
    end_date: endISO,
  });

  // 2. Sentiment by platform
  const { data: platformSentiment } = await supabase.rpc('get_platform_sentiment', {
    start_date: startISO,
    end_date: endISO,
  });

  // 3. Top topics
  const { data: topTopics } = await supabase.rpc('get_top_topics', {
    start_date: startISO,
    end_date: endISO,
    max_count: 10,
  });

  // 4. Daily sentiment trend
  const { data: dailyTrend } = await supabase.rpc('get_daily_sentiment_trend', {
    start_date: startISO,
    end_date: endISO,
  });

  // 5. Volume comparison
  const { count: currentVolume } = await supabase
    .from('posts')
    .select('*', { count: 'exact', head: true })
    .gte('posted_at', startISO)
    .lte('posted_at', endISO);

  const { count: priorVolume } = await supabase
    .from('posts')
    .select('*', { count: 'exact', head: true })
    .gte('posted_at', priorStart)
    .lte('posted_at', priorEnd);

  // 6. Top negative posts (by engagement)
  const { data: topNegativePosts } = await supabase
    .from('posts')
    .select('content, author_handle, post_url, metadata, sentiment_scores(sentiment, confidence)')
    .eq('sentiment_scores.sentiment', 'negative')
    .gte('posted_at', startISO)
    .lte('posted_at', endISO)
    .order('posted_at', { ascending: false })
    .limit(5);

  // 7. Competitor comparison
  const { data: competitorSentiment } = await supabase.rpc('get_competitor_sentiment', {
    start_date: startISO,
    end_date: endISO,
  });

  // ── Build prompt ───────────────────────────────────────────────

  const dataContext = JSON.stringify({
    period: { start: startISO, end: endISO },
    overallSentiment: sentimentCounts,
    platformBreakdown: platformSentiment,
    topTopics: topTopics,
    dailyTrend: dailyTrend,
    volumeComparison: {
      current: currentVolume,
      prior: priorVolume,
      changePercent: priorVolume && priorVolume > 0
        ? (((currentVolume ?? 0) - priorVolume) / priorVolume) * 100
        : null,
    },
    topNegativePosts: topNegativePosts?.map((p) => ({
      content: p.content.slice(0, 200),
      author: p.author_handle,
    })),
    competitorComparison: competitorSentiment,
  }, null, 2);

  const INSIGHTS_SYSTEM_PROMPT = `You are a senior brand analytics strategist for Odido, a Dutch telecommunications company. You are reviewing social media sentiment data to generate actionable business insights.

Your task: Analyze the provided data and produce 3-5 insights. Each insight must be:
1. Specific and data-backed (reference actual numbers from the data)
2. Actionable (tell the team what they should DO, not just what happened)
3. Categorized as one of: "trend" (ongoing pattern), "anomaly" (unusual event), "opportunity" (positive thing to capitalize on), or "risk" (threat requiring attention)
4. Assigned a severity: "info" (FYI, no action needed immediately), "warning" (should be addressed soon), or "critical" (requires immediate attention)

Return a JSON array of insight objects. Each object has:
- "content": string (2-4 sentences, specific and actionable)
- "category": "trend" | "anomaly" | "opportunity" | "risk"
- "severity": "info" | "warning" | "critical"

Severity guidelines:
- "critical": negative sentiment > 40% OR volume spike > 200% OR a single post with viral negative engagement
- "warning": negative sentiment 25-40% OR notable topic shift OR competitor outperforming
- "info": stable or positive trends, minor observations, opportunities

Return ONLY valid JSON (no markdown fences).`;

  const userPrompt = `Here is the aggregated social media sentiment data for Odido for the period ${periodStart.toLocaleDateString()} to ${periodEnd.toLocaleDateString()}:

${dataContext}

Generate 3-5 actionable insights based on this data.`;

  // ── Call Claude ─────────────────────────────────────────────────

  const response = await anthropic.messages.create({
    model: MODEL,
    max_tokens: 2048,
    system: INSIGHTS_SYSTEM_PROMPT,
    messages: [{ role: 'user', content: userPrompt }],
  });

  const textBlock = response.content.find((b) => b.type === 'text');
  if (!textBlock || textBlock.type !== 'text') {
    throw new Error('No text in Claude insights response');
  }

  let insights: Insight[];
  try {
    insights = JSON.parse(textBlock.text);
  } catch {
    const jsonMatch = textBlock.text.match(/\[[\s\S]*\]/);
    if (!jsonMatch) throw new Error('Failed to parse insights JSON');
    insights = JSON.parse(jsonMatch[0]);
  }

  // Validate
  insights = insights
    .filter((ins) =>
      typeof ins.content === 'string' &&
      ['trend', 'anomaly', 'opportunity', 'risk'].includes(ins.category) &&
      ['info', 'warning', 'critical'].includes(ins.severity),
    )
    .slice(0, 5);

  // ── Persist ────────────────────────────────────────────────────

  for (const insight of insights) {
    await supabase.from('insights').insert({
      report_id: reportId ?? null,
      content: insight.content,
      category: insight.category,
      severity: insight.severity,
      generated_at: new Date().toISOString(),
    });
  }

  return { insights, reportId: reportId ?? null };
}
```

### 4.2 Required Supabase RPC Functions

These Postgres functions aggregate data needed by the insights engine. They should be created via migrations.

```sql
-- Get sentiment counts for a period
CREATE OR REPLACE FUNCTION get_sentiment_counts(start_date timestamptz, end_date timestamptz)
RETURNS TABLE(sentiment text, count bigint) AS $$
BEGIN
  RETURN QUERY
    SELECT ss.sentiment::text, COUNT(*)
    FROM sentiment_scores ss
    WHERE ss.analyzed_at >= start_date AND ss.analyzed_at <= end_date
    GROUP BY ss.sentiment;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get sentiment breakdown per platform
CREATE OR REPLACE FUNCTION get_platform_sentiment(start_date timestamptz, end_date timestamptz)
RETURNS TABLE(platform_name text, sentiment text, count bigint) AS $$
BEGIN
  RETURN QUERY
    SELECT pl.name, ss.sentiment::text, COUNT(*)
    FROM sentiment_scores ss
    JOIN posts p ON p.id = ss.post_id
    JOIN platforms pl ON pl.id = p.platform_id
    WHERE ss.analyzed_at >= start_date AND ss.analyzed_at <= end_date
    GROUP BY pl.name, ss.sentiment
    ORDER BY pl.name, ss.sentiment;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get top topics with sentiment breakdown
CREATE OR REPLACE FUNCTION get_top_topics(start_date timestamptz, end_date timestamptz, max_count integer DEFAULT 10)
RETURNS TABLE(topic_name text, total bigint, positive bigint, neutral bigint, negative bigint) AS $$
BEGIN
  RETURN QUERY
    SELECT
      t.name,
      COUNT(*) AS total,
      COUNT(*) FILTER (WHERE ss.sentiment = 'positive') AS positive,
      COUNT(*) FILTER (WHERE ss.sentiment = 'neutral') AS neutral,
      COUNT(*) FILTER (WHERE ss.sentiment = 'negative') AS negative
    FROM post_topics pt
    JOIN topics t ON t.id = pt.topic_id
    JOIN sentiment_scores ss ON ss.post_id = pt.post_id
    WHERE ss.analyzed_at >= start_date AND ss.analyzed_at <= end_date
    GROUP BY t.name
    ORDER BY total DESC
    LIMIT max_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get daily sentiment trend
CREATE OR REPLACE FUNCTION get_daily_sentiment_trend(start_date timestamptz, end_date timestamptz)
RETURNS TABLE(day date, positive bigint, neutral bigint, negative bigint) AS $$
BEGIN
  RETURN QUERY
    SELECT
      DATE(ss.analyzed_at) AS day,
      COUNT(*) FILTER (WHERE ss.sentiment = 'positive') AS positive,
      COUNT(*) FILTER (WHERE ss.sentiment = 'neutral') AS neutral,
      COUNT(*) FILTER (WHERE ss.sentiment = 'negative') AS negative
    FROM sentiment_scores ss
    WHERE ss.analyzed_at >= start_date AND ss.analyzed_at <= end_date
    GROUP BY DATE(ss.analyzed_at)
    ORDER BY day;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get competitor sentiment comparison
CREATE OR REPLACE FUNCTION get_competitor_sentiment(start_date timestamptz, end_date timestamptz)
RETURNS TABLE(competitor_name text, positive bigint, neutral bigint, negative bigint, total bigint) AS $$
BEGIN
  RETURN QUERY
    SELECT
      COALESCE(c.name, 'Odido') AS competitor_name,
      COUNT(*) FILTER (WHERE ss.sentiment = 'positive') AS positive,
      COUNT(*) FILTER (WHERE ss.sentiment = 'neutral') AS neutral,
      COUNT(*) FILTER (WHERE ss.sentiment = 'negative') AS negative,
      COUNT(*) AS total
    FROM posts p
    JOIN sentiment_scores ss ON ss.post_id = p.id
    LEFT JOIN competitors c ON c.id = p.competitor_id
    WHERE ss.analyzed_at >= start_date AND ss.analyzed_at <= end_date
    GROUP BY COALESCE(c.name, 'Odido')
    ORDER BY total DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

---

## 5. Report Generation

**File:** `/lib/reports/generate.ts`

### 5.1 Report Content JSON Schema

```typescript
export interface ReportContent {
  /** One-paragraph AI-generated executive summary */
  executiveSummary: string;

  /** Sentiment distribution for the report period */
  sentimentBreakdown: {
    positive: { count: number; percentage: number };
    neutral: { count: number; percentage: number };
    negative: { count: number; percentage: number };
    total: number;
  };

  /** Top topics with counts and sentiment split */
  topTopics: Array<{
    name: string;
    count: number;
    sentimentSplit: { positive: number; neutral: number; negative: number };
  }>;

  /** Most notable posts (positive and negative) */
  topPosts: {
    mostPositive: Array<{
      content: string;
      authorHandle: string;
      platform: string;
      postUrl: string;
      confidence: number;
    }>;
    mostNegative: Array<{
      content: string;
      authorHandle: string;
      platform: string;
      postUrl: string;
      confidence: number;
    }>;
  };

  /** Comparison to the equivalent prior period */
  periodComparison: {
    volumeChange: { current: number; prior: number; changePercent: number };
    sentimentShift: {
      positiveChange: number; // percentage point change
      neutralChange: number;
      negativeChange: number;
    };
  };

  /** Platform-level breakdown */
  platformBreakdown: Array<{
    platform: string;
    postCount: number;
    sentimentSplit: { positive: number; neutral: number; negative: number };
  }>;

  /** AI-generated insights (from the insights engine) */
  insights: Array<{
    content: string;
    category: string;
    severity: string;
  }>;
}

export type ReportType = 'daily' | 'weekly' | 'monthly';
```

### 5.2 `generateReport()` Function

```typescript
'use server';

import Anthropic from '@anthropic-ai/sdk';
import { createClient } from '@/lib/supabase/server';
import { generateInsights } from '@/lib/analysis/insights';
import type { ReportContent, ReportType } from './types';

const anthropic = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY! });
const MODEL = 'claude-sonnet-4-20250514';

/**
 * Calculate the period boundaries for a report type.
 */
function getReportPeriod(type: ReportType): { start: Date; end: Date } {
  const now = new Date();
  const end = new Date(now.getFullYear(), now.getMonth(), now.getDate()); // start of today

  switch (type) {
    case 'daily': {
      const start = new Date(end);
      start.setDate(start.getDate() - 1);
      return { start, end };
    }
    case 'weekly': {
      const start = new Date(end);
      start.setDate(start.getDate() - 7);
      return { start, end };
    }
    case 'monthly': {
      const start = new Date(end);
      start.setMonth(start.getMonth() - 1);
      return { start, end };
    }
  }
}

/**
 * Generate a complete report for the given type.
 *
 * Flow:
 * 1. Calculate period boundaries and prior-period boundaries
 * 2. Query all aggregate data from Supabase (using RPCs and direct queries)
 * 3. Generate insights for the period via the insights engine
 * 4. Ask Claude to write an executive summary from the data
 * 5. Assemble ReportContent JSON
 * 6. Insert into the `reports` table
 * 7. Return the report ID
 */
export async function generateReport(type: ReportType): Promise<{
  reportId: string;
  content: ReportContent;
}> {
  const supabase = await createClient();
  const { start, end } = getReportPeriod(type);

  // Prior period for comparison
  const periodLengthMs = end.getTime() - start.getTime();
  const priorStart = new Date(start.getTime() - periodLengthMs);
  const priorEnd = start;

  const startISO = start.toISOString();
  const endISO = end.toISOString();
  const priorStartISO = priorStart.toISOString();
  const priorEndISO = priorEnd.toISOString();

  // ── Data queries ───────────────────────────────────────────────

  // Current period sentiment
  const { data: currentSentiment } = await supabase.rpc('get_sentiment_counts', {
    start_date: startISO,
    end_date: endISO,
  });

  // Prior period sentiment
  const { data: priorSentiment } = await supabase.rpc('get_sentiment_counts', {
    start_date: priorStartISO,
    end_date: priorEndISO,
  });

  // Top topics
  const { data: topTopicsRaw } = await supabase.rpc('get_top_topics', {
    start_date: startISO,
    end_date: endISO,
    max_count: 10,
  });

  // Platform breakdown
  const { data: platformBreakdownRaw } = await supabase.rpc('get_platform_sentiment', {
    start_date: startISO,
    end_date: endISO,
  });

  // Top positive posts
  const { data: topPositive } = await supabase
    .from('posts')
    .select('content, author_handle, post_url, platforms(name), sentiment_scores(sentiment, confidence)')
    .eq('sentiment_scores.sentiment', 'positive')
    .gte('posted_at', startISO)
    .lte('posted_at', endISO)
    .order('sentiment_scores.confidence', { ascending: false })
    .limit(5);

  // Top negative posts
  const { data: topNegative } = await supabase
    .from('posts')
    .select('content, author_handle, post_url, platforms(name), sentiment_scores(sentiment, confidence)')
    .eq('sentiment_scores.sentiment', 'negative')
    .gte('posted_at', startISO)
    .lte('posted_at', endISO)
    .order('sentiment_scores.confidence', { ascending: false })
    .limit(5);

  // Volume comparison
  const { count: currentVolume } = await supabase
    .from('posts')
    .select('*', { count: 'exact', head: true })
    .gte('posted_at', startISO)
    .lte('posted_at', endISO);

  const { count: priorVolume } = await supabase
    .from('posts')
    .select('*', { count: 'exact', head: true })
    .gte('posted_at', priorStartISO)
    .lte('posted_at', priorEndISO);

  // ── Build sentiment breakdown ──────────────────────────────────

  const sentimentMap = new Map<string, number>();
  for (const row of currentSentiment ?? []) {
    sentimentMap.set(row.sentiment, Number(row.count));
  }
  const total = (sentimentMap.get('positive') ?? 0) + (sentimentMap.get('neutral') ?? 0) + (sentimentMap.get('negative') ?? 0);

  const sentimentBreakdown = {
    positive: { count: sentimentMap.get('positive') ?? 0, percentage: total > 0 ? ((sentimentMap.get('positive') ?? 0) / total) * 100 : 0 },
    neutral: { count: sentimentMap.get('neutral') ?? 0, percentage: total > 0 ? ((sentimentMap.get('neutral') ?? 0) / total) * 100 : 0 },
    negative: { count: sentimentMap.get('negative') ?? 0, percentage: total > 0 ? ((sentimentMap.get('negative') ?? 0) / total) * 100 : 0 },
    total,
  };

  // Prior period for comparison
  const priorMap = new Map<string, number>();
  for (const row of priorSentiment ?? []) {
    priorMap.set(row.sentiment, Number(row.count));
  }
  const priorTotal = (priorMap.get('positive') ?? 0) + (priorMap.get('neutral') ?? 0) + (priorMap.get('negative') ?? 0);

  const periodComparison = {
    volumeChange: {
      current: currentVolume ?? 0,
      prior: priorVolume ?? 0,
      changePercent: (priorVolume ?? 0) > 0
        ? (((currentVolume ?? 0) - (priorVolume ?? 0)) / (priorVolume ?? 1)) * 100
        : 0,
    },
    sentimentShift: {
      positiveChange: sentimentBreakdown.positive.percentage - (priorTotal > 0 ? ((priorMap.get('positive') ?? 0) / priorTotal) * 100 : 0),
      neutralChange: sentimentBreakdown.neutral.percentage - (priorTotal > 0 ? ((priorMap.get('neutral') ?? 0) / priorTotal) * 100 : 0),
      negativeChange: sentimentBreakdown.negative.percentage - (priorTotal > 0 ? ((priorMap.get('negative') ?? 0) / priorTotal) * 100 : 0),
    },
  };

  // ── Generate insights ──────────────────────────────────────────

  const { insights } = await generateInsights(start, end);

  // ── Generate executive summary via Claude ──────────────────────

  const summaryPrompt = `You are writing the executive summary paragraph for a ${type} brand sentiment report for Odido (Dutch telecom). Based on the following data, write a concise 3-5 sentence executive summary highlighting the most important findings.

Data:
- Period: ${start.toLocaleDateString()} to ${end.toLocaleDateString()}
- Total posts analyzed: ${total}
- Sentiment: ${sentimentBreakdown.positive.percentage.toFixed(1)}% positive, ${sentimentBreakdown.neutral.percentage.toFixed(1)}% neutral, ${sentimentBreakdown.negative.percentage.toFixed(1)}% negative
- Volume change vs prior period: ${periodComparison.volumeChange.changePercent.toFixed(1)}%
- Positive sentiment shift: ${periodComparison.sentimentShift.positiveChange > 0 ? '+' : ''}${periodComparison.sentimentShift.positiveChange.toFixed(1)}pp
- Negative sentiment shift: ${periodComparison.sentimentShift.negativeChange > 0 ? '+' : ''}${periodComparison.sentimentShift.negativeChange.toFixed(1)}pp
- Top topics: ${(topTopicsRaw ?? []).slice(0, 5).map((t: { topic_name: string }) => t.topic_name).join(', ')}

Key insights: ${insights.map((i) => i.content).join(' ')}

Write ONLY the summary paragraph. No heading, no bullet points. Professional tone.`;

  const summaryResponse = await anthropic.messages.create({
    model: MODEL,
    max_tokens: 512,
    messages: [{ role: 'user', content: summaryPrompt }],
  });

  const summaryText = summaryResponse.content.find((b) => b.type === 'text');
  const executiveSummary = summaryText && summaryText.type === 'text' ? summaryText.text : 'Executive summary unavailable.';

  // ── Assemble report content ────────────────────────────────────

  const topTopics = (topTopicsRaw ?? []).map((t: { topic_name: string; total: number; positive: number; neutral: number; negative: number }) => ({
    name: t.topic_name,
    count: Number(t.total),
    sentimentSplit: {
      positive: Number(t.positive),
      neutral: Number(t.neutral),
      negative: Number(t.negative),
    },
  }));

  // Restructure platform data
  const platformMap = new Map<string, { postCount: number; positive: number; neutral: number; negative: number }>();
  for (const row of platformBreakdownRaw ?? []) {
    const existing = platformMap.get(row.platform_name) ?? { postCount: 0, positive: 0, neutral: 0, negative: 0 };
    const count = Number(row.count);
    existing.postCount += count;
    if (row.sentiment === 'positive') existing.positive += count;
    if (row.sentiment === 'neutral') existing.neutral += count;
    if (row.sentiment === 'negative') existing.negative += count;
    platformMap.set(row.platform_name, existing);
  }

  const platformBreakdown = Array.from(platformMap.entries()).map(([platform, data]) => ({
    platform,
    postCount: data.postCount,
    sentimentSplit: { positive: data.positive, neutral: data.neutral, negative: data.negative },
  }));

  const formatPostList = (posts: typeof topPositive) =>
    (posts ?? []).map((p: any) => ({
      content: p.content.slice(0, 300),
      authorHandle: p.author_handle,
      platform: p.platforms?.name ?? 'Unknown',
      postUrl: p.post_url,
      confidence: p.sentiment_scores?.[0]?.confidence ?? 0,
    }));

  const reportContent: ReportContent = {
    executiveSummary,
    sentimentBreakdown,
    topTopics,
    topPosts: {
      mostPositive: formatPostList(topPositive),
      mostNegative: formatPostList(topNegative),
    },
    periodComparison,
    platformBreakdown,
    insights: insights.map((i) => ({ content: i.content, category: i.category, severity: i.severity })),
  };

  // ── Persist ────────────────────────────────────────────────────

  const title = `${type.charAt(0).toUpperCase() + type.slice(1)} Report - ${start.toLocaleDateString()} to ${end.toLocaleDateString()}`;

  const { data: report, error } = await supabase
    .from('reports')
    .insert({
      title,
      type,
      content: reportContent,
      generated_at: new Date().toISOString(),
      period_start: startISO,
      period_end: endISO,
    })
    .select('id')
    .single();

  if (error || !report) {
    throw new Error(`Failed to insert report: ${error?.message}`);
  }

  return { reportId: report.id, content: reportContent };
}
```

### 5.3 Cron Scheduling Strategy

Reports are generated on these schedules (configured in `vercel.json` or the external scheduler):

| Report type | Schedule (cron expression) | Description |
|-------------|--------------------------|-------------|
| daily       | `0 6 * * *`             | Every day at 06:00 UTC |
| weekly      | `0 7 * * 1`             | Every Monday at 07:00 UTC |
| monthly     | `0 8 1 * *`             | First of every month at 08:00 UTC |

The cron route (`/app/api/cron/reports/route.ts`) determines which report type(s) to generate based on the current day.

---

## 6. Response Suggestions

**File:** `/lib/analysis/responses.ts`

### 6.1 Types

```typescript
export interface ResponseSuggestion {
  /** Short label describing the tone: "empathetic", "informational", "escalation" */
  tone: 'empathetic' | 'informational' | 'escalation';

  /** Human-readable label for UI display */
  toneLabel: string;

  /** The suggested response text, ready to copy/paste */
  text: string;
}
```

### 6.2 `suggestResponse()` Function

```typescript
'use server';

import Anthropic from '@anthropic-ai/sdk';
import type { ResponseSuggestion } from './types';

const anthropic = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY! });
const MODEL = 'claude-sonnet-4-20250514';

const RESPONSE_SYSTEM_PROMPT = `You are a social media response specialist for Odido, a Dutch telecommunications company. Your job is to draft response options for social media posts about Odido.

You will be given:
1. The original post content
2. The detected sentiment (positive, neutral, or negative)

You must generate exactly 3 response suggestions, each with a different tone:

1. **Empathetic** (tone: "empathetic"): Lead with understanding and acknowledgment of the customer's feelings. Show genuine care. If the post is negative, validate their frustration before offering help. If positive, share in their enthusiasm. Keep it warm and human.

2. **Informational** (tone: "informational"): Focus on providing helpful, factual information. Direct the user to relevant resources, explain next steps, or clarify the situation. Professional but approachable.

3. **Escalation** (tone: "escalation"): Offer to take the conversation to a private channel (DM, email, phone) for deeper resolution. Show urgency and commitment to resolving the issue. Include a clear call-to-action.

Response guidelines:
- Keep each response under 280 characters (Twitter-friendly length) unless the post is from Reddit (then up to 500 characters)
- Use "Odido" as the brand name, never abbreviate
- Never use corporate jargon
- Never be dismissive or defensive
- For negative posts: acknowledge the issue, apologize if appropriate, offer concrete next step
- For positive posts: thank them genuinely, engage with what they said specifically
- For neutral posts: provide helpful information, invite further conversation
- Write in English (the tool is English-only in v1)
- Do not use hashtags in responses
- Do not start with "Hi" or "Hello" -- jump straight into the substance

Return a JSON array of exactly 3 objects, each with:
- "tone": "empathetic" | "informational" | "escalation"
- "toneLabel": human-readable label (e.g., "Empathetic & Caring", "Helpful & Informative", "Escalate to DM")
- "text": the response text

Return ONLY valid JSON (no markdown fences).`;

/**
 * Generate 3 response suggestions for a given social media post.
 *
 * @param postContent - The full text of the social media post
 * @param sentiment   - The detected sentiment: "positive", "neutral", or "negative"
 * @param platform    - Optional platform slug for character-limit tuning
 * @returns Array of 3 ResponseSuggestion objects
 */
export async function suggestResponse(
  postContent: string,
  sentiment: string,
  platform?: string,
): Promise<ResponseSuggestion[]> {
  const userPrompt = `Original post (${platform ?? 'social media'}):
"${postContent}"

Detected sentiment: ${sentiment}

Generate 3 response suggestions with different tones.`;

  const response = await anthropic.messages.create({
    model: MODEL,
    max_tokens: 1024,
    system: RESPONSE_SYSTEM_PROMPT,
    messages: [{ role: 'user', content: userPrompt }],
  });

  const textBlock = response.content.find((b) => b.type === 'text');
  if (!textBlock || textBlock.type !== 'text') {
    throw new Error('No text in Claude response');
  }

  let suggestions: ResponseSuggestion[];
  try {
    suggestions = JSON.parse(textBlock.text);
  } catch {
    const jsonMatch = textBlock.text.match(/\[[\s\S]*\]/);
    if (!jsonMatch) throw new Error('Failed to parse response suggestions JSON');
    suggestions = JSON.parse(jsonMatch[0]);
  }

  // Validate and ensure exactly 3 suggestions
  const validTones = ['empathetic', 'informational', 'escalation'] as const;
  suggestions = suggestions.filter(
    (s) =>
      typeof s.text === 'string' &&
      typeof s.tone === 'string' &&
      validTones.includes(s.tone as typeof validTones[number]),
  );

  // Map tone labels if missing
  const toneLabels: Record<string, string> = {
    empathetic: 'Empathetic & Caring',
    informational: 'Helpful & Informative',
    escalation: 'Escalate to DM',
  };

  return suggestions.map((s) => ({
    ...s,
    toneLabel: s.toneLabel || toneLabels[s.tone] || s.tone,
  }));
}
```

### 6.3 Tone Label Determination

Tone labels are determined by a combination of:

1. **Claude's response** -- the model generates a `toneLabel` for each suggestion (e.g., "Empathetic & Understanding", "Quick Fix Guide").
2. **Fallback mapping** -- if Claude omits the label, we fall back to a static mapping:
   - `empathetic` -> "Empathetic & Caring"
   - `informational` -> "Helpful & Informative"
   - `escalation` -> "Escalate to DM"

This dual approach lets Claude provide contextually appropriate labels (e.g., "Celebratory" for a positive post's empathetic response) while ensuring we always have a valid label.
