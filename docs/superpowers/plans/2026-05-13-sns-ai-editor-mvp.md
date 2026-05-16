# SNS AI Editor MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Rails/SQLite MVP skeleton for the AI SNS editor with authentication, account connection placeholders, post scheduling, publishing state, metrics, dashboard views, and AI report persistence.

**Architecture:** Rails 8 monolith using SQLite, Hotwire, ERB, Active Job, and Solid Queue. Domain behavior is split into models, jobs, and service adapters so Meta/OpenAI integrations can be mocked locally and replaced with official API calls through server-side services.

**Tech Stack:** Ruby 3.4.2, Rails 8.1.3, SQLite, Puma, Turbo/Stimulus, Solid Queue, Rails encrypted attributes.

---

### Task 1: Scaffold Rails App

**Files:**
- Create Rails app files in `/Users/futurewave/Documents/dev/thread-auto`

- [ ] Generate the Rails app in the current directory with SQLite, Hotwire, and default Rails 8 components.
- [ ] Run `bin/rails db:prepare`.
- [ ] Run `bin/rails test`.

### Task 2: Domain Models

**Files:**
- Create models and migrations for `User`, `SocialAccount`, `Post`, `PostPublication`, `PostMetric`, `AiReport`, and `FailureLog`.

- [ ] Add enums and validations for platforms, statuses, report types, and failure areas.
- [ ] Add uniqueness constraints for platform publications and metric snapshot timestamps.
- [ ] Add encrypted token fields on `SocialAccount`.
- [ ] Run migrations and model tests.

### Task 3: Authentication And Navigation

**Files:**
- Create session controller, user registration controller, layout navigation, and route guards.

- [ ] Implement email/password sign up and sign in using `has_secure_password`.
- [ ] Add current-user helpers and redirect unauthenticated users to sign in.
- [ ] Add app navigation for Dashboard, Posts, New Post, Calendar, Analytics, AI Reports, Accounts, and Settings.

### Task 4: Post Composition And Scheduling

**Files:**
- Create `PostsController`, post forms, preview, list, and detail screens.

- [ ] Support draft save, scheduled save, and immediate publish action.
- [ ] Create one `PostPublication` per selected platform.
- [ ] Validate Instagram image URL presence for Instagram publishing.
- [ ] Show failed status and error messages.

### Task 5: Publishing And Metrics Jobs

**Files:**
- Create publishing services and Active Jobs for scheduled publishing and metric collection.

- [ ] Implement mock Meta publisher adapter with the same interface as the real adapter.
- [ ] Implement idempotent publication transitions from scheduled to publishing to published or failed.
- [ ] Implement metric collection snapshots with duplicate prevention.
- [ ] Log failures to `FailureLog`.

### Task 6: Dashboard And Analytics

**Files:**
- Create dashboard and analytics controllers/views.

- [ ] Show account status, weekly post count, weekly views, weekly engagement, top posts, and scheduled posts.
- [ ] Show platform filters, metric tables, engagement ranking, and recent metrics.

### Task 7: Accounts And AI Reports

**Files:**
- Create accounts and AI reports controllers/views.

- [ ] Add mock Meta connect/disconnect flow when credentials are absent.
- [ ] Store connected Threads and Instagram account status.
- [ ] Generate and persist AI weekly reports through a mock/local adapter.
- [ ] Show report list and detail screens.

### Task 8: Verification

**Files:**
- Update tests and run local checks.

- [ ] Run `bin/rails test`.
- [ ] Start `bin/rails server`.
- [ ] Open the app and verify core pages render.
- [ ] Record any unsupported real Meta API pieces as environment-backed adapter gaps.
