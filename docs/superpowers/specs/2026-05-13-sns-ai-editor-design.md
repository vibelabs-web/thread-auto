# SNS AI Editor Design

## Goal

Build a Ruby on Rails MVP for an AI SNS editor that lets one user connect Meta accounts, draft and schedule Threads/Instagram posts, track publishing state and metrics, and generate stored AI reports.

## Architecture

Use a Rails monolith with SQLite, Hotwire, ERB views, Active Job, and Solid Queue. Keep Meta API and AI calls behind service objects so local development can use mock adapters when credentials are missing, while production can switch to real server-side API calls.

## Core Models

- `User`: email/password authentication for MVP access control.
- `SocialAccount`: connected Meta, Threads, and Instagram account metadata with encrypted tokens.
- `Post`: author-owned content draft with body, caption, image URL, status, and schedule time.
- `PostPublication`: one platform-specific publishing attempt for a post, including remote ID, status, and error details.
- `PostMetric`: timestamped metric snapshots per publication.
- `AiReport`: stored weekly/monthly/platform/content idea reports.
- `FailureLog`: operational failure trail for OAuth, publishing, metrics, and AI report jobs.

## Main Flows

Users sign in, connect a Meta account, compose one post for Threads, Instagram, or both, save as draft, schedule, or publish immediately. Background jobs publish due posts with row locking and idempotent platform publications. Metrics jobs collect platform metrics at the requested intervals and store time-series snapshots. AI report generation reads recent posts and metrics, then stores a report body for later review.

## Security And Policy

Tokens are encrypted with Rails encryption. Meta client secrets and AI keys stay in server environment variables. All external API calls run server-side. The MVP only supports user-approved accounts, reviewed posting, and official Meta API adapter boundaries; browser automation and cookie/session based login are excluded.

## UI

The first version uses utilitarian Rails views: Dashboard, Posts, New Post, Calendar, Analytics, AI Reports, Accounts, and Settings. The UI prioritizes status visibility, failed-job inspection, scheduled work, and recent performance over decorative marketing pages.

## Test Strategy

Use Rails model, job, and service tests around status transitions, due-post selection, duplicate prevention, adapter fallback behavior, metrics storage, and AI report persistence. System-level UI verification is done by running the Rails app locally and opening the main screens.
