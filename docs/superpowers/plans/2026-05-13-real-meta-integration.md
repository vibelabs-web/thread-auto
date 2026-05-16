# Real Meta Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace local mock account connection, publishing, and metric collection with real server-side Meta OAuth and official API calls for Instagram and Threads.

**Architecture:** Add separate OAuth flows for Instagram Graph API via Facebook Login and Threads API via Threads OAuth. Store encrypted access tokens in `SocialAccount`, publish through platform adapters, collect insights through platform adapters, and surface missing credential/errors in the UI.

**Tech Stack:** Rails 8.1.3, SQLite, Net::HTTP, Rails encrypted attributes, Active Job, official Meta Graph API and Threads API endpoints.

---

### Task 1: OAuth Routes And Controller

**Files:**
- Modify: `config/routes.rb`
- Modify: `app/controllers/accounts_controller.rb`

- [ ] Add routes for Instagram OAuth start/callback and Threads OAuth start/callback.
- [ ] Replace mock connect button behavior with redirects to real OAuth authorization URLs.
- [ ] Log and show clear errors when required env vars are missing.

### Task 2: Meta API Services

**Files:**
- Create: `app/services/meta/config.rb`
- Create: `app/services/meta/http_client.rb`
- Create: `app/services/meta/facebook_oauth.rb`
- Create: `app/services/meta/threads_oauth.rb`
- Modify: `app/services/meta/publisher.rb`
- Modify: `app/services/meta/metrics_collector.rb`

- [ ] Exchange OAuth codes for access tokens server-side.
- [ ] Discover Instagram business accounts from Facebook Pages.
- [ ] Discover Threads profile from `/me`.
- [ ] Publish Instagram image posts with media container plus media publish.
- [ ] Publish Threads text posts with container plus publish.
- [ ] Fetch insight metrics and normalize them into existing `PostMetric` columns.

### Task 3: UI And Tests

**Files:**
- Modify: `app/views/accounts/index.html.erb`
- Modify: `app/views/settings/show.html.erb`
- Modify: tests under `test/`

- [ ] Show real credential requirements and callback URLs.
- [ ] Remove mock wording from UI and controller behavior.
- [ ] Update tests to create real-shaped account records without hitting external APIs.
- [ ] Add focused service tests with fake HTTP clients for OAuth URL generation and publishing request shape.

### Task 4: Verification

**Files:**
- No new files.

- [ ] Run `bin/rails test`.
- [ ] Run `bin/rubocop`.
- [ ] Verify Accounts page renders in the in-app browser.
