# SNS AI 편집장 MVP 구축 및 Meta/Instagram 실제 연동 기록

작성일: 2026-05-14  
프로젝트: `/Users/futurewave/Documents/dev/thread-auto`  
기술 스택: Ruby on Rails, SQLite, Solid Queue

이 문서는 `SNS AI 편집장` MVP를 Rails/SQLite로 스캐폴딩하고, mock 데이터가 아닌 실제 Meta/Instagram OAuth 연동까지 성공시킨 작업 기록이다. 실패한 시도 자체보다 최종적으로 성공한 구현과 설정을 중심으로 정리한다.

## 1. 시작점

초기 제품 요구사항은 Instagram과 Threads에 콘텐츠를 예약 발행하고, 성과 데이터를 수집해 AI 리포트와 다음 콘텐츠 아이디어를 제안하는 웹서비스였다.

MVP 범위는 다음으로 좁혔다.

- 사용자 로그인
- Meta OAuth 계정 연결
- Threads 계정 연결
- Instagram 계정 연결
- Threads 텍스트 게시 구조
- Instagram 단일 이미지 게시 구조
- 예약 게시 구조
- 게시 상태 저장
- 실패 로그 저장
- 게시물 성과 수집 구조
- 기본 대시보드
- AI 주간 리포트 생성 구조

명시적으로 제외한 것은 다음과 같다.

- 비공식 API
- 브라우저 자동화 기반 로그인
- 쿠키/세션 탈취 방식
- 무검수 AI 자동 게시
- 대량 계정 운영
- 댓글/DM 자동화
- 경쟁자 또는 타인 계정 분석

## 2. Rails 프로젝트 스캐폴딩

Rails와 SQLite를 사용해 MVP 웹앱을 구성했다.

구현된 주요 화면은 다음과 같다.

- Dashboard
- Posts
- New Post
- Calendar
- Analytics
- AI Reports
- Accounts
- Settings

주요 라우트는 다음과 같이 구성했다.

- `/` -> Dashboard
- `/posts`
- `/posts/new`
- `/calendar`
- `/analytics`
- `/ai_reports`
- `/accounts`
- `/settings`
- `/accounts/instagram/start`
- `/accounts/instagram/callback`
- `/accounts/threads/start`
- `/accounts/threads/callback`
- `/accounts/disconnect`

## 3. 데이터 모델

MVP에 필요한 핵심 테이블을 구성했다.

### users

서비스 사용자 계정이다. 각 사용자는 자신의 게시물, 연결 계정, AI 리포트, 실패 로그를 가진다.

### social_accounts

Meta/Instagram/Threads 계정 연결 정보를 저장한다.

주요 필드:

- `provider`
- `platform`
- `remote_account_id`
- `account_name`
- `access_token`
- `refresh_token`
- `token_expires_at`
- `connected_at`
- `disconnected_at`
- `status`
- `last_error`

보안상 중요한 점:

- `access_token`은 Rails Active Record Encryption으로 암호화 저장한다.
- `refresh_token`도 암호화 저장한다.
- OAuth client secret은 서버 환경변수에서만 읽는다.

### posts

사용자가 작성한 원본 콘텐츠다.

주요 필드:

- `title`
- `body`
- `instagram_caption`
- `image_url`
- `scheduled_at`
- `status`
- `last_error`

상태:

- `draft`
- `scheduled`
- `publishing`
- `published`
- `failed`

### post_publications

하나의 post가 Threads 또는 Instagram에 발행되는 플랫폼별 발행 단위다.

주요 필드:

- `post_id`
- `social_account_id`
- `platform`
- `status`
- `scheduled_for`
- `remote_post_id`
- `published_at`
- `locked_at`
- `error_code`
- `error_message`

이 구조 덕분에 하나의 작성 글을 Threads와 Instagram에 각각 다른 발행 상태로 관리할 수 있다.

### post_metrics

게시물 성과 수집 결과를 시계열로 저장한다.

Threads 수집 대상:

- `views`
- `likes`
- `replies`
- `reposts`
- `quotes`

Instagram 수집 대상:

- `reach`
- `impressions`
- `likes`
- `comments`
- `saves`
- `shares`
- `views`

구현상 Instagram API metric 이름은 `saved`로 요청하고, 내부 저장 필드는 `saves`로 매핑했다.

### ai_reports

AI 리포트 생성 결과를 저장한다.

주요 필드:

- `report_type`
- `period_start`
- `period_end`
- `platform`
- `title`
- `body`
- `status`
- `generated_at`

### failure_logs

OAuth, 게시, 성과 수집, AI 리포트 생성 중 발생한 오류를 저장한다.

주요 필드:

- `user_id`
- `post_id`
- `post_publication_id`
- `area`
- `message`
- `metadata`

## 4. 화면별 구현 내용

### Dashboard

현재 주간 게시 수, 조회/참여 요약, 연결 계정 상태, 예약 게시 예정 목록을 보여주는 기본 대시보드 구조를 만들었다.

### Posts

게시물 목록, 상태 필터, 플랫폼 필터, 검색, 상세 보기 구조를 만들었다.

상태 필터:

- `draft`
- `scheduled`
- `publishing`
- `published`
- `failed`

플랫폼 필터:

- `threads`
- `instagram`

### New Post

하나의 작성 화면에서 Threads와 Instagram 발행 대상을 선택할 수 있게 했다.

입력 항목:

- 제목
- Threads 본문
- Instagram 캡션
- Instagram 이미지 URL
- 플랫폼 선택
- 예약 시간

액션:

- 임시 저장
- 예약 저장
- 즉시 게시

Instagram 게시를 선택한 경우 `image_url`이 없으면 검증 오류가 발생하도록 했다.

### Calendar

예약 게시물을 달력/일정 관점에서 확인할 수 있는 기본 화면을 만들었다.

### Analytics

게시물별 성과와 참여율을 확인할 수 있는 기본 분석 화면을 만들었다.

### AI Reports

주간 리포트 생성 버튼, 기존 리포트 목록, 리포트 상세 보기 구조를 만들었다.

현재 AI 리포트 생성기는 실제 외부 LLM 호출 전 단계의 서버 측 리포트 생성 구조다. 게시물과 성과 데이터를 읽어 요약, 패턴, 다음 콘텐츠 아이디어, Threads 초안, Instagram 캡션 초안, 주의사항을 저장한다.

### Accounts

계정 연결 상태와 OAuth 설정 상태를 확인하는 화면을 만들었다.

기능:

- Connect Instagram
- Connect Threads
- Disconnect all
- Instagram OAuth 설정 ready/missing env 표시
- Threads OAuth 설정 ready/missing env 표시
- Meta Developer에 등록해야 할 redirect URI 표시
- 연결된 계정 목록 표시

## 5. 예약 게시 구조

예약 게시를 위해 Solid Queue 기반 job 구조를 만들었다.

구현된 job:

- `PublishDuePostsJob`
- `PublishPostJob`
- `PublishPublicationJob`
- `CollectMetricsJob`

`config/recurring.yml`에 `publish_due_posts`를 등록했다.

```yaml
publish_due_posts:
  class: PublishDuePostsJob
  schedule: every minute
```

동작 흐름:

1. `PublishDuePostsJob`이 `scheduled_at <= Time.current`인 scheduled post를 찾는다.
2. 각 post에 대해 `PublishPostJob`을 enqueue한다.
3. `PublishPostJob`이 플랫폼별 `PostPublication`을 발행 대상으로 넘긴다.
4. `PublishPublicationJob`이 `with_lock`으로 중복 발행을 방지한다.
5. 성공 시 `remote_post_id`, `published_at`, `published` 상태를 저장한다.
6. 실패 시 `failed` 상태와 실패 사유를 저장하고 `failure_logs`에 기록한다.
7. 성공 후 `CollectMetricsJob`을 enqueue한다.

중복 발행 방지 장치:

- publication이 이미 `published`면 job이 즉시 종료된다.
- publication을 `with_lock`으로 잠근 뒤 다시 `published?`를 확인한다.
- 발행 중에는 `publishing` 상태와 `locked_at`을 기록한다.

## 6. Meta API 서비스 계층

Meta API 호출을 컨트롤러에 직접 넣지 않고 서비스 계층으로 분리했다.

구현된 서비스:

- `Meta::Config`
- `Meta::HttpClient`
- `Meta::FacebookOAuth`
- `Meta::ThreadsOAuth`
- `Meta::Publisher`
- `Meta::MetricsCollector`
- `Meta::ApiError`
- `Meta::ConfigurationError`

### Meta::Config

환경변수와 API endpoint, scope를 관리한다.

주요 환경변수:

```bash
META_APP_ID=...
META_APP_SECRET=...

THREADS_APP_ID=...
THREADS_APP_SECRET=...

INSTAGRAM_APP_ID=...
INSTAGRAM_APP_SECRET=...

META_LOGIN_CONFIG_ID=...
META_OAUTH_BASE_URL=...
META_GRAPH_VERSION=v24.0
```

정리:

- `META_APP_ID` / `META_APP_SECRET`: Meta 기본 앱 ID와 앱 시크릿
- `THREADS_APP_ID` / `THREADS_APP_SECRET`: Threads용 앱이 별도로 있을 때 사용
- `INSTAGRAM_APP_ID` / `INSTAGRAM_APP_SECRET`: Instagram API 화면에 표시되는 Instagram 앱 ID와 시크릿
- `META_LOGIN_CONFIG_ID`: Facebook Login for Business 구성 ID를 사용할 때 필요
- `META_OAUTH_BASE_URL`: OAuth callback URL을 만들 때 사용하는 외부 접근 가능 base URL

### Instagram direct OAuth

Instagram 연결은 최종적으로 direct Instagram Login 방식으로 성공했다.

사용 endpoint:

- authorization: `https://www.instagram.com/oauth/authorize`
- short token exchange: `https://api.instagram.com/oauth/access_token`
- long-lived token exchange: `https://graph.instagram.com/access_token`
- profile fetch: `https://graph.instagram.com/v24.0/me`

사용 scope:

- `instagram_business_basic`
- `instagram_business_content_publish`
- `instagram_business_manage_insights`

### Threads OAuth

Threads 연결 구조도 구현했다.

사용 endpoint:

- authorization: `https://threads.net/oauth/authorize`
- token exchange: `https://graph.threads.net/v1.0/oauth/access_token`
- long-lived token exchange: `https://graph.threads.net/v1.0/access_token`
- profile fetch: `https://graph.threads.net/v1.0/me`

사용 scope:

- `threads_basic`
- `threads_content_publish`
- `threads_manage_insights`

## 7. Meta Developer 설정 기록

### 7.1 앱 생성

Meta Developers에서 새 앱을 만들었다.

선택한 흐름:

1. Meta Developers 접속
2. 앱 만들기
3. 앱 이름과 연락처 이메일 입력
4. Threads API 액세스 선택
5. 비즈니스 포트폴리오 선택
6. 게시 요구 사항 확인
7. 앱 생성

앱 생성 후 앱 설정의 기본 설정 화면에서 앱 ID와 앱 시크릿을 확인했다.

### 7.2 Threads와 Instagram 앱 값 구분

처음에는 Meta 기본 앱 ID와 Instagram 앱 ID가 같은지 혼동할 수 있었다.

최종 정리:

- Meta 앱 기본 설정의 앱 ID/앱 시크릿은 `META_APP_ID`, `META_APP_SECRET`에 넣는다.
- Threads가 별도 앱이면 `THREADS_APP_ID`, `THREADS_APP_SECRET`에 별도로 넣는다.
- Instagram API 화면에 별도 Instagram 앱 ID/시크릿이 표시되면 `INSTAGRAM_APP_ID`, `INSTAGRAM_APP_SECRET`에 넣는다.

이번 실제 연결에서는 Instagram API 화면의 Instagram 앱 ID/시크릿을 `INSTAGRAM_APP_ID`, `INSTAGRAM_APP_SECRET`로 사용했다.

### 7.3 Instagram 사용 사례 추가

앱 대시보드에서 Instagram 관련 사용 사례를 추가했다.

선택한 흐름:

1. 이용 사례 추가
2. 콘텐츠 관리 계열 선택
3. Instagram에서 메시지 및 콘텐츠 관리 맞춤 설정 이용 사례 선택
4. Instagram API 화면 진입
5. 필요한 권한 추가

추가한 핵심 권한:

- `instagram_business_content_publish`
- `instagram_business_manage_insights`

Instagram API 화면에는 필수 메시지 권한도 안내되지만, 이번 MVP의 핵심 성공 목표는 게시/인사이트용 OAuth 연결이었다.

### 7.4 localhost redirect URI 문제

처음에는 다음 redirect URI를 등록하려고 했다.

```text
http://127.0.0.1:3000/accounts/instagram/callback
http://localhost:3000/accounts/instagram/callback
```

그러나 Instagram Business Login 설정에서는 localhost/127.0.0.1 redirect URI만으로는 저장 또는 OAuth 흐름이 안정적으로 완료되지 않았다.

최종적으로 실제 접근 가능한 HTTPS URL이 필요하다고 판단하고 Cloudflare quick tunnel을 사용했다.

### 7.5 trycloudflare 터널

Cloudflare quick tunnel을 실행해 로컬 Rails 서버를 외부 HTTPS URL로 노출했다.

최종 성공에 사용한 형태:

```bash
META_OAUTH_BASE_URL=https://<trycloudflare-url>
```

Meta Developer에 등록한 redirect URI 형태:

```text
https://<trycloudflare-url>/accounts/instagram/callback
https://<trycloudflare-url>/accounts/threads/callback
```

Rails development 환경에서도 해당 tunnel host를 허용하도록 `config/environments/development.rb`를 보완했다.

### 7.6 Instagram 테스터 승인

개발 모드 앱에서는 앱 역할에 등록되지 않은 Instagram 계정으로 OAuth 연결을 완료할 수 없다.

따라서 테스트할 Instagram 계정을 앱 역할에서 Instagram 테스터로 추가하고, 해당 Instagram 계정에서 초대를 수락했다.

성공한 흐름:

1. Meta Developers
2. 앱 역할
3. 역할
4. 사람 추가
5. Instagram 테스터 선택
6. Instagram 사용자명 입력
7. Instagram 계정으로 이동
8. 설정
9. 앱 및 웹사이트
10. 테스터 초대 수락

이번 작업에서는 `heavywriter0` 계정이 `vibelabs-auto-IG` 앱의 Instagram 테스터 초대를 수락한 뒤 OAuth 동의 화면을 통과했다.

## 8. Rails OAuth callback 보완

OAuth 시작은 `localhost:3000`에서 하고 callback은 trycloudflare 도메인으로 돌아오는 구조였다.

이 경우 브라우저 입장에서는 도메인이 달라져 Rails session cookie가 이어지지 않을 수 있다. 실제로 Instagram 동의는 성공했지만 callback 후 로그인 화면으로 떨어지는 문제가 있었다.

해결:

- OAuth start URL에 서명된 `state` 파라미터를 추가했다.
- `state` 안에 `user_id`와 `platform`을 넣었다.
- `Rails.application.message_verifier(:oauth_state)`로 서명하고 20분 만료를 걸었다.
- callback에서는 session이 없더라도 `state`를 검증해 사용자와 플랫폼을 복원한다.
- callback 성공 후 `session[:user_id] ||= user.id`로 세션을 다시 잡는다.

구현된 컨트롤러 흐름:

- `instagram_start`
  - `oauth_state("instagram")` 생성
  - Instagram OAuth URL에 state 포함
- `instagram_callback`
  - `oauth_user!("instagram")`로 session 또는 state에서 user 복원
  - code를 access token으로 교환
  - long-lived token으로 교환
  - profile 조회
  - `social_accounts`에 연결 저장

Threads도 같은 방식으로 state를 적용했다.

## 9. 실제 Instagram OAuth 연결 성공 결과

최종적으로 mock 데이터가 아닌 실제 Instagram OAuth 연결에 성공했다.

성공 화면:

- Accounts 화면에 `Instagram account connected.` notice 표시
- Connected accounts 테이블에 실제 계정 표시

DB 확인 결과:

```text
instagram | heavywriter0 | connected | token expires 2026-07-12 15:01
```

저장된 정보:

- platform: `instagram`
- account name: `heavywriter0`
- status: `connected`
- token expiry: `2026-07-12 15:01`

access token과 refresh token은 평문이 아니라 Rails 암호화 필드에 저장된다.

## 10. 게시 서비스 구현 내용

### Threads 텍스트 게시

`Meta::Publisher`에 Threads 텍스트 게시 흐름을 구현했다.

흐름:

1. `/{threads_user_id}/threads`에 `media_type=TEXT`, `text=...`로 creation container 생성
2. `/{threads_user_id}/threads_publish`로 실제 게시
3. 반환된 id를 `remote_post_id`로 저장

### Instagram 단일 이미지 게시

Instagram 단일 이미지 게시 흐름을 구현했다.

흐름:

1. `/{instagram_user_id}/media`에 `image_url`, `caption`으로 media container 생성
2. `/{instagram_user_id}/media_publish`로 실제 게시
3. 반환된 id를 `remote_post_id`로 저장

검증:

- Instagram 게시에는 `image_url`이 필수다.
- 계정이 `connected` 상태가 아니면 게시하지 않는다.
- 본문이 없으면 게시하지 않는다.

## 11. 성과 수집 서비스 구현 내용

`Meta::MetricsCollector`를 구현했다.

Threads:

- `/{remote_post_id}/insights`
- metric: `views,likes,replies,reposts,quotes`

Instagram:

- `/{remote_post_id}/insights`
- metric: `reach,impressions,likes,comments,saved,shares,views`

수집 결과는 `post_metrics`에 저장할 수 있는 attribute 형태로 normalize한다.

## 12. 테스트와 검증

구현 후 Rails 테스트와 RuboCop을 통과했다.

실행한 검증:

```bash
bin/rails test
bin/rubocop
```

확인된 결과:

```text
9 runs, 67 assertions, 0 failures
81 files inspected, no offenses
```

실제 DB 확인 명령:

```bash
bin/rails runner 'puts SocialAccount.all.map { |a| [a.platform, a.account_name, a.remote_account_id, a.status, a.token_expires_at&.strftime("%Y-%m-%d %H:%M")].join(" | ") }'
```

확인 결과:

```text
instagram | heavywriter0 | 26678962321752904 | connected | 2026-07-12 15:01
```

## 13. 최종 상태

현재까지 성공한 상태는 다음과 같다.

- Rails/SQLite 기반 MVP 앱 생성 완료
- 사용자 로그인 구조 구현 완료
- 주요 메뉴와 화면 구현 완료
- 게시물 작성/임시 저장/예약/즉시 게시 구조 구현 완료
- 플랫폼별 발행 단위 구조 구현 완료
- 예약 게시 job 구조 구현 완료
- 게시 중복 방지 lock 구조 구현 완료
- 실패 로그 구조 구현 완료
- Meta OAuth 서비스 계층 구현 완료
- Instagram direct OAuth 구현 완료
- Threads OAuth 구조 구현 완료
- 실제 Instagram 계정 `heavywriter0` 연결 성공
- Instagram long-lived token 저장 성공
- Accounts 화면에서 실제 연결 계정 확인 성공
- Rails callback domain/session 문제를 signed state로 해결
- 테스트와 RuboCop 통과

## 14. 운영 시 주의사항

### 14.1 터널 URL은 바뀔 수 있다

Cloudflare quick tunnel URL은 임시 URL이다. 터널을 재시작하면 URL이 바뀔 수 있다.

URL이 바뀌면 다음을 함께 갱신해야 한다.

- `.env`의 `META_OAUTH_BASE_URL`
- Meta Developer의 Instagram redirect URI
- Meta Developer의 Threads redirect URI
- Rails 서버 재시작

### 14.2 production에서는 고정 HTTPS 도메인이 필요하다

실서비스에서는 trycloudflare 임시 URL 대신 고정 HTTPS 도메인을 사용해야 한다.

예:

```text
https://app.example.com/accounts/instagram/callback
https://app.example.com/accounts/threads/callback
```

### 14.3 앱 검수 전에는 개발/테스터 범위로 제한된다

Meta 앱이 개발 모드일 때는 등록된 관리자, 개발자, 테스터 계정 중심으로만 테스트할 수 있다.

일반 사용자에게 배포하려면 필요한 권한에 대해 Meta 앱 검수를 통과해야 한다.

### 14.4 token과 secret은 문서에 기록하지 않는다

문서에는 다음 값을 실제로 적지 않는다.

- `META_APP_SECRET`
- `THREADS_APP_SECRET`
- `INSTAGRAM_APP_SECRET`
- access token
- refresh token
- Rails encryption key

## 15. 다음 작업 후보

이번 작업으로 실제 Instagram OAuth 연결까지 성공했으므로 다음 단계는 다음 순서가 적절하다.

1. 실제 Instagram 이미지 게시 end-to-end 테스트
2. Threads OAuth 실제 연결 테스트
3. Threads 텍스트 게시 end-to-end 테스트
4. 게시 후 성과 수집 job 실제 API 검증
5. AI 리포트를 실제 LLM API 기반으로 교체
6. 이미지 업로드 지원
7. production용 고정 도메인과 Meta 앱 검수 준비

