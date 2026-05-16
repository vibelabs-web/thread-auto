# SNS AI 편집장 재구축 가이드

작성일: 2026-05-14
대상: 본 시스템(Threads/Instagram 자동 발행·성과 분석 SaaS)을 같은 구조로 처음부터 다시 만들고자 하는 개발자

이 문서는 우리가 실제로 만들면서 부딪힌 함정과 우회 경로를 포함한, 검증된 재구축 순서입니다. **Meta API 콘솔 설정**이 전체 작업의 70% 난이도를 차지하므로 그 부분에 분량을 집중했습니다.

---

## 0. 결과물 개요

- **무엇을 만드는가**: 사용자가 Threads와 Instagram 계정을 OAuth로 연결하고, 한 화면에서 글을 작성해 양쪽에 동시 발행하며, 발행된 글의 성과(조회·좋아요·답글·리포스트 등)를 자동 수집해 통계 대시보드로 분석해주는 웹서비스.
- **기술 스택**: Ruby on Rails 8.x + SQLite + Solid Queue + Hotwire(Turbo/Stimulus) + Pretendard 한글 폰트.
- **외부 의존성**: Meta Developer 콘솔(vibelabs-auto와 같은 자체 앱), Cloudflare Quick Tunnel(개발용 HTTPS), Meta Graph API v24.0, Threads Graph API v1.0.
- **개발 인원·시간 가정**: 1인 개발자 기준 **순수 코딩 1~2일 + Meta 콘솔 설정·테스터 승인 1일 + 디자인·통계 대시보드 1일 = 4~5일** 정도. Meta 콘솔 설정에서 모르면 반나절씩 그냥 사라집니다.

---

## 1. 전체 작업 순서 한눈에 보기

| Phase | 작업 | 결과물 | 핵심 함정 |
|-------|------|--------|-----------|
| 1 | 사전 준비 | Meta 개발자 계정, 비즈니스 포트폴리오, Threads 테스트 계정, Cloudflare tunnel | Threads 테스트 계정의 페이스북 연결 |
| 2 | Rails 스캐폴딩 | `rails new` + 사용자 로그인 + 8개 화면 | 거의 없음 |
| 3 | 데이터 모델 | 7개 테이블, ActiveRecord Encryption | `encrypts` 컬럼명 미스매치 (1번 함정) |
| 4 | **Meta API 콘솔 설정** | 콜백 URL 3종, 테스터 등록·수락, App ID 3종 | 모든 함정이 여기 모임 |
| 5 | OAuth 흐름 구현 | Instagram/Threads 연결 callback | trycloudflare 도메인 vs localhost session |
| 6 | 기존 글 임포트 | `Meta::Importer` + 자동 메트릭 수집 | `me/threads` 안 됨 → 명시적 user_id 필요 |
| 7 | 게시·예약 | `Meta::Publisher` + Solid Queue | Solid Queue worker 가동 누락 |
| 8 | UI/UX | Pretendard, 사이드바, 플랫폼별 카드 분리 | 플랫폼 구분이 약하면 사용자가 혼동 |
| 9 | 통계 대시보드 | KPI 5종, 요일·시간대·길이별 분석 | 데이터 없으면 작동 안하는 것처럼 보임 |

---

## 2. 사전 준비 (Phase 1)

### 2.1 필요한 계정

1. **Meta 개발자 계정** — `https://developers.facebook.com/`. 본인 Facebook 계정에 개발자 권한이 활성화돼 있어야 함.
2. **Meta 비즈니스 포트폴리오** — `https://business.facebook.com/`. 앱을 비즈니스 인증과 연결할 때 필요. 본인이 관리자인 비즈니스 1개 생성.
3. **테스트용 Instagram 계정** — 반드시 비즈니스/크리에이터 계정으로 전환되어 있어야 함. 일반 개인 계정은 Graph API 호출 불가.
4. **테스트용 Threads 계정** — Instagram 계정과 연동된 Threads 프로필. 실제로 글이 몇 개 게시되어 있어야 임포트 후 분석이 의미 있음.

### 2.2 개발 도구

```bash
# Ruby (rbenv 권장)
rbenv install 3.4.2
rbenv local 3.4.2

# Rails 8.1+
gem install rails -v 8.1.3

# Cloudflare Tunnel (개발용 외부 HTTPS URL)
brew install cloudflared
```

### 2.3 외부 HTTPS URL이 필요한 이유

Meta OAuth는 redirect URI가 **HTTPS**여야 합니다(`localhost`도 가능하다는 문서가 있지만 Threads는 실질적으로 거부함). 개발 단계에서는 다음과 같이 임시 터널을 띄웁니다:

```bash
cloudflared tunnel --url http://localhost:3000
# → https://<random-words>.trycloudflare.com 발급
```

이 도메인을 `META_OAUTH_BASE_URL` 환경변수로 Rails에 알려주고, 동시에 Meta 콘솔에도 등록합니다. **터널 재시작 시 도메인이 바뀐다는 점이 운영의 1번 골칫거리**라서 PR 머지 직전엔 고정 도메인으로 옮길 준비를 해야 합니다.

---

## 3. Rails 스캐폴딩 (Phase 2)

### 3.1 프로젝트 생성

```bash
rails new sns-ai-editor --database=sqlite3 --css=propshaft --javascript=importmap
cd sns-ai-editor
```

### 3.2 Gem 추가

`Gemfile`에 추가:

```ruby
gem "bcrypt", "~> 3.1.7"
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

group :development do
  gem "dotenv-rails"
end
```

### 3.3 라우트 (`config/routes.rb`)

```ruby
Rails.application.routes.draw do
  root "dashboard#show"

  resource :registration, only: [:new, :create]
  resource :session,      only: [:new, :create, :destroy]

  resources :posts do
    member { post :publish }
  end

  resource  :calendar,  only: :show
  resource  :analytics, only: :show
  resources :ai_reports, only: [:index, :show, :create]

  resources :accounts, only: [:index] do
    collection do
      get    "instagram/start",    action: :instagram_start
      get    "instagram/callback", action: :instagram_callback
      get    "threads/start",      action: :threads_start
      get    "threads/callback",   action: :threads_callback
      post   :sync_imports
      delete :disconnect
    end
  end

  resource :settings, only: :show
end
```

### 3.4 사용자 로그인

`has_secure_password` 기반. `email` + `password_digest` + `name` 3개 필드면 충분합니다. 비밀번호 재설정·이메일 인증은 MVP 범위 밖.

---

## 4. 데이터 모델 (Phase 3)

7개 테이블이 핵심입니다.

| 테이블 | 용도 | 핵심 컬럼 |
|--------|------|----------|
| `users` | 사용자 | `email`, `password_digest`, `name` |
| `social_accounts` | SNS 연결 | `platform`, `remote_account_id`, **`access_token`**, **`refresh_token`**, `token_expires_at`, `status` |
| `posts` | 작성·임포트된 글 | `title`, `body`, `instagram_caption`, `image_url`, `scheduled_at`, `status`, `published_at` |
| `post_publications` | 플랫폼별 발행 단위 | `post_id`, `social_account_id`, `platform`, `status`, `remote_post_id`, `published_at`, `error_*` |
| `post_metrics` | 시계열 성과 | `post_publication_id`, `captured_at`, `views`, `likes`, `replies`, `reposts`, `quotes`, `comments`, `saves`, `shares`, `engagement_rate` |
| `ai_reports` | AI 리포트 | `report_type`, `period_start/end`, `body` |
| `failure_logs` | 실패 추적 | `area`(oauth/publish/import/metrics), `message`, `metadata` |

### ⚠️ 함정 1: ActiveRecord Encryption 컬럼명

Rails 8 `encrypts :access_token` 은 **같은 이름의 컬럼(`access_token`)** 에 base64 ciphertext 를 저장합니다. 옛 `attr_encrypted` 관습에 따라 `access_token_ciphertext` 라는 컬럼명을 만들면 setter 가 silent fail 합니다 — 저장은 되지 않지만 에러도 안 나서 OAuth 가 성공한 것처럼 보입니다. **API 호출 시점에야 `Invalid OAuth 2.0 Access Token` 에러로 발견됩니다.**

올바른 migration:

```ruby
create_table :social_accounts do |t|
  t.references :user, null: false, foreign_key: true
  t.string  :provider, default: "meta", null: false
  t.string  :platform, null: false                # "threads" or "instagram"
  t.string  :remote_account_id
  t.string  :account_name
  t.text    :access_token                          # ← _ciphertext 가 아님!
  t.text    :refresh_token                         # ← 마찬가지
  t.datetime :token_expires_at
  t.string  :status, default: "connected", null: false
  t.datetime :connected_at
  t.datetime :disconnected_at
  t.text    :last_error
  t.timestamps
end
```

그리고 `config/initializers/active_record_encryption.rb` 또는 credentials 에 키 3종 설정:

```bash
bin/rails db:encryption:init
# → 출력된 키 3개를 credentials.yml.enc 또는 .env 에 저장
```

---

## 5. Meta API 콘솔 설정 (Phase 4) — 본 문서의 핵심

이 단계가 전체 작업의 60~70%입니다. 실제 순서대로, 우리가 부딪힌 함정과 해결책을 함께 기록합니다.

### 5.1 큰 그림: 하나의 Meta 앱 안에 두 개의 use case

직관과 다른 점부터: **Meta 앱 1개 안에 "Threads API 액세스" use case 와 "Instagram에서 메시지 및 콘텐츠 관리" use case 가 따로 들어갑니다.** 그리고 각 use case 마다 **별도의 App ID/Secret** 이 발급됩니다.

```
Meta 앱 (이름: vibelabs-auto)
├── 기본 앱 ID/Secret        → META_APP_ID, META_APP_SECRET
├── Threads API use case
│   └── Threads 앱 ID/Secret → THREADS_APP_ID, THREADS_APP_SECRET   ← 별도!
└── Instagram API use case
    └── Instagram 앱 ID/Secret → INSTAGRAM_APP_ID, INSTAGRAM_APP_SECRET  ← 또 별도!
```

처음 보면 "왜 ID 가 세 개나 있지?" 싶지만, **OAuth 시작 URL의 `client_id` 와 토큰 교환 시 사용하는 secret 은 반드시 해당 플랫폼 use case 의 것**이어야 합니다. `META_APP_ID` 로 Threads OAuth 를 시도하면 `1349168` 에러가 나며 차단됩니다.

`.env` 에는 그래서 다음 세 쌍을 모두 채워둡니다:

```bash
META_APP_ID=...
META_APP_SECRET=...

THREADS_APP_ID=...
THREADS_APP_SECRET=...

INSTAGRAM_APP_ID=...
INSTAGRAM_APP_SECRET=...

META_OAUTH_BASE_URL=https://<your-tunnel>.trycloudflare.com
META_GRAPH_VERSION=v24.0
```

### 5.2 앱 생성

1. `https://developers.facebook.com/apps/` → **앱 만들기**
2. **앱 이름 + 연락처 이메일** 입력
3. 다음 화면에서 **"이용 사례 추가"** 선택지 중 **"Threads API 액세스"** 부터 선택. 비즈니스 포트폴리오 연결을 묻습니다 — 미리 만들어둔 비즈니스 선택.
4. 앱 생성 완료. 좌측 메뉴에 **이용 사례**, **앱 역할**, **앱 설정** 이 나타남.

이 시점에서 **앱 설정 → 기본 설정** 화면의 `앱 ID` 와 `앱 시크릿 코드` 가 `META_APP_ID/META_APP_SECRET` 입니다. 이 값들로는 Threads/Instagram OAuth 가 **작동하지 않습니다**. 다음 단계에서 별도 ID 를 발급받아야 합니다.

### 5.3 앱 기본 설정 채우기

좌측 메뉴 → **앱 설정 → 기본 설정** 에서 다음을 채워야 OAuth 가 통과합니다:

- **개인정보처리방침 URL** — 임시로라도 GitHub Gist 등에 짧은 문서를 올려 링크
- **앱 아이콘** — 1024×1024 png
- **카테고리** — "비즈니스 및 페이지" 정도
- **앱 도메인** — `META_OAUTH_BASE_URL` 의 호스트 부분 (예: `xxx.trycloudflare.com`)

> 💡 이 설정은 한 번만 해두면 됩니다. Instagram 이 통과했는데 Threads 가 "양식을 저장할 수 없음" 으로 차단되는 경우는 **이 설정 문제가 아니라 use case 내부 설정 문제**일 가능성이 큽니다 (다음 단계 참고).

### 5.4 Threads API 액세스 설정 — 가장 까다로움

좌측 메뉴 → **이용 사례** → **Threads API 액세스** → **사용자 정의(Customize)** 클릭.

화면 왼쪽 sub-nav에 **권한 및 기능** 과 **설정** 두 탭이 있습니다.

#### 5.4.1 권한 및 기능 탭

다음 권한을 모두 **+ 추가** 클릭하여 추가합니다(기본 `threads_basic` 외에는 안 추가돼 있는 경우가 많음):

- `threads_basic` — 본인 글 조회 (필수)
- `threads_content_publish` — 본인 명의로 게시 (필수)
- `threads_manage_insights` — 본인 글 인사이트 (분석에 필요)
- (선택) `threads_delete`, `threads_manage_replies`

권한이 누락된 채로 OAuth 를 시도하면 **scope 가 무시되거나 동의 화면에서 항목이 사라집니다**. 발견이 늦으면 임포트가 0건 나오는 식으로 증상이 우회적이라 시간을 잡아먹습니다.

#### 5.4.2 설정 탭 — 함정 2와 함정 3이 여기 모임

**Threads 앱 ID** 와 **Threads 앱 시크릿 코드** 가 여기 표시됩니다. 이게 바로 `THREADS_APP_ID`, `THREADS_APP_SECRET` 의 출처입니다. 메인 앱 ID 와 다른 별도 값입니다.

화면 아래쪽에 다음 3개의 입력 필드가 있습니다:

1. **리디렉션 콜백 URL** (chip 형식)
2. **제거 콜백 URL** (textbox)
3. **삭제 콜백 URL** (textbox)

#### ⚠️ 함정 2: 콜백 URL 3개 모두 채워야 저장됨

가장 발견하기 어려웠던 함정입니다. 리디렉션 콜백 URL만 채우고 저장 버튼을 누르면 "**양식을 저장할 수 없음 — 모든 정보가 정확하게 입력되었는지 확인한 후 다시 시도해주세요**" 라는 일반적인 에러가 뜹니다. 어느 필드가 문제인지 안 알려줍니다.

**해결**: 세 URL 모두 같은 호스트로 채워주면 통과합니다. 실제 endpoint 가 없어도 형식 검증만 통과하면 됩니다.

```text
리디렉션 콜백 URL : https://<tunnel>.trycloudflare.com/accounts/threads/callback
제거 콜백 URL     : https://<tunnel>.trycloudflare.com/accounts/threads/deauthorize
삭제 콜백 URL     : https://<tunnel>.trycloudflare.com/accounts/threads/data_deletion
```

(추후 GDPR 대응이 필요하면 실제 endpoint 를 만들면 됩니다. MVP 단계에선 form 통과용으로만 채워도 됨.)

저장 성공 시 페이지 새로고침 후에도 chip 이 유지됩니다. 새로고침했을 때 빈 값이면 **저장이 안 된 것**이니 다시 시도하세요.

#### 5.4.3 설정 탭 하단 — 사용자 토큰 생성기 & 테스터 등록

설정 탭 아래로 스크롤하면 **사용자 토큰 생성기** 섹션이 있고, **"Threads 테스터 추가 또는 삭제"** 버튼이 있습니다.

#### ⚠️ 함정 3: Threads 테스터는 여기서 추가하는 게 진짜 경로

좌측 메뉴 "앱 역할 → 역할" 에서 사람을 추가하면서 "Threads 테스터" 라디오를 선택하는 방법도 있긴 한데, **그쪽으로 시도하면 "A Facebook Developer Account is required" 같은 모호한 경고를 만나기 쉽습니다**. 우리가 검증한 경로는:

1. **이용 사례 → Threads API 액세스 → 설정** 화면 하단의 **"Threads 테스터 추가 또는 삭제"** 클릭
2. 검색창에 Threads 사용자명(예: `heavywriter0`) 입력 → 드롭다운에서 본인 계정 선택
3. **추가** 클릭 → 역할 목록에 "Threads 테스터 / 대기 중" 으로 표시됨

#### ⚠️ 함정 4: 초대는 Threads 쪽에서 수락해야 활성화됨

대기 중 상태로는 OAuth 가 통과하지 못 합니다. `1349245 — Invalid Request: The user has not accepted the invite to test the app.` 에러가 납니다.

**수락 경로**: `https://www.threads.net/settings/website_permissions` 로 이동(테스터 본인 계정으로 로그인 상태에서) → 받은 초대 목록에서 우리 앱 이름을 찾아 **수락** 버튼 클릭.

수락 후 1~2분 안에 OAuth 흐름이 통과하기 시작합니다.

### 5.5 Instagram API 액세스 설정

거의 같은 패턴이지만 약간의 차이가 있습니다.

좌측 메뉴 → **이용 사례** → **Instagram에서 메시지 및 콘텐츠 관리** → **사용자 정의**.

#### 5.5.1 권한

- `instagram_business_basic` — 본인 미디어 조회
- `instagram_business_content_publish` — 게시
- `instagram_business_manage_insights` — 인사이트

Instagram 은 메시지 권한도 안내에 떠 있지만 MVP 단계에선 무시해도 됩니다.

#### 5.5.2 설정 탭에서 발급되는 ID

여기서 표시되는 **Instagram 앱 ID/시크릿** 이 `INSTAGRAM_APP_ID/INSTAGRAM_APP_SECRET` 입니다. 또 별도 값입니다.

#### 5.5.3 리디렉션 콜백 URL

Threads 와 마찬가지로 3종 다 채워야 안정적으로 저장됩니다:

```text
리디렉션 콜백 URL : https://<tunnel>.trycloudflare.com/accounts/instagram/callback
제거 콜백 URL     : https://<tunnel>.trycloudflare.com/accounts/instagram/deauthorize
삭제 콜백 URL     : https://<tunnel>.trycloudflare.com/accounts/instagram/data_deletion
```

#### 5.5.4 Instagram 테스터 등록

설정 탭 하단의 **"Instagram 테스터 추가 또는 삭제"** 로 동일 사용자명 입력 → 추가. 그 다음 **Instagram 앱 (모바일)** 에서:

```
설정 → 앱 및 웹사이트 → 테스터 초대 → 수락
```

수락 후 OAuth 가 통과합니다.

### 5.6 trycloudflare 도메인 갱신 운영 메모

터널 재시작 시 도메인이 바뀝니다. 그때마다 **다음 6개 위치를 동기화** 해야 OAuth 가 살아 있습니다:

1. `.env` 의 `META_OAUTH_BASE_URL`
2. **앱 설정 → 기본 설정 → 앱 도메인**
3. Threads use case **설정 → 리디렉션 콜백 URL** (chip 3종)
4. Threads use case **설정 → 제거/삭제 콜백 URL**
5. Instagram use case **설정 → 리디렉션 콜백 URL** (chip 3종)
6. Instagram use case **설정 → 제거/삭제 콜백 URL**

production 으로 갈 때는 고정 HTTPS 도메인 1개로 통일하고 위 6곳에 일관되게 등록합니다.

### 5.7 자주 만나는 에러 코드 색인

| 코드 | 메시지 | 진짜 원인 | 해결 |
|------|--------|----------|------|
| `1349168` | 차단된 URL — 리디렉션 URI 화이트리스트 없음 | redirect URI 미등록 또는 use case 의 콜백 URL 저장 실패 | 5.4.2 / 5.5.3 |
| `1349245` | The user has not accepted the invite | 테스터 대기 중 | 5.4.3 → 5.4.4 |
| `190` | Invalid OAuth 2.0 Access Token | `encrypts` 컬럼 미스매치로 token 이 빈 값 | 4장 함정 1 |
| "양식을 저장할 수 없음" | 콘솔 저장 실패 | 콜백 URL 3종 중 누락 | 5.4.2 |

---

## 6. OAuth 흐름 구현 (Phase 5)

### 6.1 서비스 클래스 구조

`app/services/meta/` 아래에 다음 6개 클래스를 둡니다:

```
Meta::Config              # 환경변수와 endpoint 상수
Meta::HttpClient          # Net::HTTP 래퍼, ApiError 변환
Meta::ApiError            # status, payload 보존
Meta::ConfigurationError  # 환경변수 누락
Meta::FacebookOAuth       # Instagram direct + Facebook Login for Business
Meta::ThreadsOAuth        # Threads OAuth
```

### 6.2 Threads OAuth endpoint

```
authorization : https://threads.net/oauth/authorize
short token   : https://graph.threads.net/v1.0/oauth/access_token
long-lived    : https://graph.threads.net/v1.0/access_token  (grant_type=th_exchange_token)
profile       : https://graph.threads.net/v1.0/me
```

scope: `threads_basic,threads_content_publish,threads_manage_insights`

### 6.3 Instagram direct OAuth endpoint

```
authorization : https://www.instagram.com/oauth/authorize
short token   : https://api.instagram.com/oauth/access_token
long-lived    : https://graph.instagram.com/access_token  (grant_type=ig_exchange_token)
profile       : https://graph.instagram.com/v24.0/me
```

scope: `instagram_business_basic,instagram_business_content_publish,instagram_business_manage_insights`

### 6.4 signed state 로 cross-domain session 우회

OAuth 시작은 `http://localhost:3000` 에서 클릭하지만 callback 은 `https://<tunnel>` 로 돌아옵니다. 도메인이 달라 **Rails session cookie 가 이어지지 않습니다.** 처음엔 동의 화면은 잘 뜨는데 callback 후 갑자기 로그인 화면으로 떨어지는 식으로 나타납니다.

해결: OAuth start URL 의 `state` 파라미터에 `user_id + platform` 을 `message_verifier(:oauth_state)` 로 서명해서 넣고, callback 에서 검증해 사용자를 복원합니다.

```ruby
# AccountsController
def oauth_state(platform)
  Rails.application.message_verifier(:oauth_state)
       .generate({ user_id: current_user.id, platform: platform }, expires_in: 20.minutes)
end

def oauth_user!(platform)
  return current_user if signed_in?
  payload = Rails.application.message_verifier(:oauth_state).verify(params.require(:state)).with_indifferent_access
  raise ActionController::BadRequest unless payload[:platform] == platform
  User.find(payload.fetch(:user_id))
end
```

callback 끝에서 `session[:user_id] ||= user.id` 로 다시 세션을 잡아줍니다.

---

## 7. 기존 글 임포트 (Phase 6)

연결한 계정의 **기존 게시물도 분석 대상에 포함되어야** 사용자가 가치를 느낍니다. 새로 발행한 글만 본다면 첫날 분석 화면이 비어있어서 작동 안 한다고 오해합니다 (실제로 우리가 그랬습니다).

### 7.1 Meta::Importer 구현

```ruby
# Threads
GET https://graph.threads.net/v1.0/{remote_account_id}/threads
  ?fields=id,media_type,text,permalink,timestamp&limit=25

# Instagram
GET https://graph.instagram.com/v24.0/{remote_account_id}/media
  ?fields=id,caption,media_type,media_url,thumbnail_url,permalink,timestamp&limit=25
```

#### ⚠️ 함정 5: `me/threads` shortcut 안 됨

Instagram Graph API 에서는 `/me/media` 가 작동하지만, Threads 에서는 `Invalid OAuth 2.0 Access Token` 으로 거부됐습니다 (토큰이 분명히 유효한데도). **항상 `/{remote_account_id}/threads` 처럼 명시적 ID 로 호출**하세요.

### 7.2 임포트 데이터 → DB 매핑

```ruby
post = user.posts.create!(
  title:        text.presence&.truncate(60) || "Threads 게시물 #{remote_id}",
  body:         text.presence || "(텍스트 없음)",
  status:       "published",
  published_at: Time.iso8601(item["timestamp"])
)
post.post_publications.create!(
  platform:        "threads",
  social_account:  account,
  status:          "published",
  remote_post_id:  remote_id,
  published_at:    Time.iso8601(item["timestamp"])
)
```

같은 `(platform, remote_post_id, user_id)` 조합이 이미 있으면 skip — 동기화 버튼을 여러 번 눌러도 중복 생성 안 되도록 가드합니다.

### 7.3 자동·수동 트리거 양쪽 제공

- **자동**: OAuth callback 직후 `ImportPostsJob.perform_later(account.id)` 호출 — 사용자가 추가 클릭 없이 분석 시작
- **수동**: 분석/계정 페이지에 **"기존 게시물 동기화"** 버튼 — 새 글이 늘었거나 처음 자동 임포트가 실패했을 때 다시 시도

### 7.4 메트릭 자동 수집 체인

`ImportPostsJob` 안에서 각 publication 에 대해 `CollectMetricsJob.perform_later(pub.id)` 를 enqueue 합니다. 그러면 임포트 직후 모든 글의 첫 메트릭이 들어와 분석 페이지가 즉시 채워집니다.

#### ⚠️ 함정 6: Solid Queue worker 가동 누락

`perform_later` 는 worker (`bin/jobs`) 가 떠 있어야 실행됩니다. 개발 중 worker 없이 분석 페이지가 비어있을 때 "버그인가?" 헷갈리기 쉽습니다. MVP 시연용으로는 **callback 안에서 `perform_now`** 로 동기 실행해도 됩니다 (HTTP 응답이 5~15초 지연되는 단점). 운영은 worker 가동이 정석.

---

## 8. 게시·예약 흐름 (Phase 7)

### 8.1 Meta::Publisher 두 가지 흐름

**Threads (텍스트 게시):**
```
POST /{user_id}/threads          {media_type: TEXT, text: ...}  → creation_id
POST /{user_id}/threads_publish  {creation_id: ...}             → media_id
```

**Instagram (단일 이미지 게시):**
```
POST /{user_id}/media            {image_url: ..., caption: ...} → creation_id
POST /{user_id}/media_publish    {creation_id: ...}             → media_id
```

### 8.2 PostPublication 라이프사이클

```
draft → scheduled → publishing → published
                              ↘ failed
```

`with_lock` 으로 중복 발행을 방지하고, 발행 중에 `locked_at` 을 찍습니다. 실패 시 `failure_logs` 에 area="publish", message, metadata 보존.

### 8.3 정기 발행 Job

`config/recurring.yml`:

```yaml
publish_due_posts:
  class: PublishDuePostsJob
  schedule: every minute
```

1분마다 `scheduled_at <= now` 인 post 를 깨워 `PublishPostJob` 으로 위임 → 각 플랫폼별 `PublishPublicationJob` 호출.

---

## 9. UI/UX (Phase 8)

### 9.1 디자인 시스템 토큰

`app/assets/stylesheets/application.css` 상단에 CSS 변수로 토큰화:

```css
:root {
  --color-primary: #4f46e5;       /* indigo */
  --color-threads: #0a0a0a;       /* Threads 흑색 */
  --color-instagram-start: #f09433;
  --color-instagram-end:   #bc1888;  /* Instagram 그라데이션 */
  --font-sans: "Pretendard Variable", Pretendard, -apple-system, sans-serif;
  --radius-lg: 14px;
  --shadow-sm: 0 1px 2px rgba(16,24,40,0.04);
}
```

Pretendard 는 jsDelivr CDN 한 줄로 끝납니다:

```html
<link rel="stylesheet"
      href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css">
```

### 9.2 레이아웃

좌측 사이드바(240px 고정) + 메인 영역. 사이드바에는 8개 메뉴(모두 한글):
**대시보드 / 게시물 / 새 게시물 / 발행 일정 / 성과 분석 / AI 리포트 / 계정 연결 / 설정**

900px 이하에서는 사이드바 숨김.

### 9.3 플랫폼 시각 구분 (가장 중요)

사용자가 가장 헷갈리는 부분이 **"이 입력란이 Threads 용인가 Instagram 용인가"** 입니다. 우리는 명시적 분리 + 브랜드 컬러 헤더로 해결:

- 글쓰기 폼 상단: 큰 토글 카드 2개 (Threads = 검정, Instagram = 그라데이션)
- 각 플랫폼별 입력 카드: 헤더에 브랜드 컬러 배경 + 플랫폼 아이콘
- 토글 OFF 시: 해당 카드 `opacity: 0.55 + pointer-events: none`
- 미리보기 박스도 플랫폼별로 분리

### 9.4 한국어 디테일

- 모든 사용자 노출 텍스트는 한글로
- `time_ago_in_words`, `number_with_delimiter` 등 한국 로케일 활용
- 요일 표시: `%w[일 월 화 수 목 금 토]`
- 날짜 포맷: `%Y년 %m월 %d일`

---

## 10. 통계 대시보드 (Phase 9)

빈 분석 화면은 사용자에게 "고장 났나?" 라는 인상을 줍니다. 데이터가 임포트되고 나면 다음 9개 카드가 표시되도록 합니다:

1. **KPI 5종**: 분석 대상 게시물 / 총 조회수 (중앙값·최대) / 총 좋아요 / 총 참여 합계 / 평균 참여율
2. **플랫폼별 비교** — CSS 막대 차트, 브랜드 컬러
3. **요일별 평균 참여율** — 어느 요일에 올리면 좋은지 즉시 식별
4. **시간대별 게시 분포** — 24칸 미니 막대
5. **참여 유형 분해** — 좋아요/답글/리포스트/인용/댓글/저장/공유 비율 (stacked bar + 범례)
6. **콘텐츠 길이 vs 평균 참여율** — 짧음/보통/긴 글/장문 4 bucket
7. **상위 5 / 하위 5** — 좌우 랭킹 카드
8. **전체 게시물 성과 테이블** — 클라이언트 사이드 정렬 (`<table class="sortable">`)
9. **최근 성과 스냅샷** — 시계열

### 10.1 클라이언트 사이드 정렬 패턴

테이블에 `class="sortable"`, 각 `<th>` 에 `data-sort="text|number|date"`, 각 `<td>` 에 `data-sort-value="..."` (raw 값). 헤더 클릭 시 JS 가 asc/desc 토글하면서 정렬. 다른 페이지에도 같은 클래스만 붙이면 자동 작동 — 재사용성 확보.

### 10.2 차트는 CSS-only 로 충분

Chart.js 같은 라이브러리 없이 `div.bar-track + div.bar-fill[style="width: N%"]` 패턴으로 막대 그래프, `conic-gradient` 또는 stacked flex 로 도넛 대체. 25개 게시물 규모에서는 충분히 가독성 있고 페이지 로드도 빠릅니다.

---

## 11. 운영 시 주의사항

1. **터널 URL 변동성** — Cloudflare Quick Tunnel 은 임시 URL. 재시작 시 도메인이 바뀌면 5.6 절의 6곳을 모두 갱신해야 함. PR 머지 전에는 고정 HTTPS 도메인으로 옮기는 게 정신건강에 좋음.
2. **개발 모드 앱은 테스터만 사용** — Meta 앱이 개발 모드일 때는 등록된 관리자·개발자·테스터 계정 중심으로만 동작. 일반 사용자에게 배포하려면 Meta 앱 검수(App Review) 통과 필요. 이 과정에서 사용 사례 영상·개인정보처리방침·이용약관·앱 사용 시나리오를 모두 제출해야 함.
3. **토큰 만료 60일** — `th_exchange_token`, `ig_exchange_token` 의 long-lived 토큰은 약 60일. 만료 전에 동일 grant 로 refresh 필요. `token_expires_at` 컬럼을 주기적으로 체크하는 job 권장.
4. **Secret 은 어디에도 기록 금지** — `.env` 는 `.gitignore` 에. 문서·로그·이슈에 토큰이나 시크릿을 적지 말 것.
5. **Rate limit** — Meta Graph API 는 시간당 호출 제한이 있음. 메트릭 수집을 게시물별로 빈번하게 돌리지 말고 하루 1~2회 정도로.

---

## 12. 트러블슈팅 체크리스트

새로운 인스턴스를 띄울 때 OAuth 가 작동하지 않으면 다음 순서로 확인합니다:

- [ ] `.env` 에 `META_APP_ID/SECRET` + `THREADS_APP_ID/SECRET` + `INSTAGRAM_APP_ID/SECRET` 6개가 모두 채워져 있다
- [ ] 세 ID 값이 서로 **다르다** (같으면 use case 별 발급 ID 를 안 가져온 것)
- [ ] `META_OAUTH_BASE_URL` 이 현재 살아 있는 HTTPS URL 이다 (`curl -I` 로 200 확인)
- [ ] Meta 콘솔 **앱 설정 → 기본 설정 → 앱 도메인** 에 위 호스트가 등록돼 있다
- [ ] Threads use case **설정 → 콜백 URL 3종** 이 모두 저장되어 있다 (새로고침 후에도 남아있어야 함)
- [ ] Instagram use case **설정 → 콜백 URL 3종** 도 마찬가지
- [ ] Threads 테스터로 등록한 계정이 `threads.net/settings/website_permissions` 에서 초대를 **수락** 했다
- [ ] Instagram 테스터로 등록한 계정이 Instagram 앱 → 설정 → 앱 및 웹사이트에서 수락했다
- [ ] `SocialAccount.column_names` 에 `access_token`, `refresh_token` 컬럼이 있다 (`_ciphertext` 아님)
- [ ] `bin/rails runner 'puts SocialAccount.first&.access_token&.length'` 이 0 이상의 숫자를 반환한다 (0 이면 토큰이 저장 안 됨)
- [ ] Solid Queue worker (`bin/jobs`) 가 가동 중이다 (자동 임포트·메트릭이 작동하려면)

---

## 13. 다음 단계 후보

이번 가이드 범위 밖이지만 production 단계에서 추가할 만한 것:

1. **AI 리포트** — 현재는 게시·성과 데이터를 룰 베이스로 요약하는 구조. 실제 LLM API 연동(Claude / GPT)으로 교체.
2. **이미지 업로드** — 외부 URL 대신 자체 S3·Cloudflare R2 업로드 + 서명 URL 발급.
3. **댓글·DM 자동화** — 현재는 의도적으로 제외(스팸 정책). 필요하면 Meta App Review 통과 후 별도 use case 추가.
4. **다중 사용자 운영** — 현재 1유저당 1Threads + 1Instagram. 한 유저에 여러 SNS 계정을 붙이려면 `social_accounts` 의 unique 인덱스 재설계.
5. **고정 도메인 + 검수 통과** — Meta 앱 검수 통과 후 trycloudflare 를 고정 HTTPS 도메인으로 교체.

---

## 부록 A. 핵심 환경변수 템플릿

```bash
# Meta 앱 (vibelabs-auto 등)
META_APP_ID=...
META_APP_SECRET=...
META_GRAPH_VERSION=v24.0

# Threads use case 발급값
THREADS_APP_ID=...
THREADS_APP_SECRET=...

# Instagram use case 발급값
INSTAGRAM_APP_ID=...
INSTAGRAM_APP_SECRET=...

# OAuth callback base URL
META_OAUTH_BASE_URL=https://<your-tunnel>.trycloudflare.com

# Active Record Encryption (bin/rails db:encryption:init 결과)
ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=...
ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=...
ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=...
```

## 부록 B. 신규 인스턴스 30분 체크리스트

1. `rails new` + Gemfile 셋팅 + `bin/rails db:create` (3분)
2. 7개 테이블 migration 작성·실행 — `access_token` 컬럼명 주의 (5분)
3. 사용자 로그인 + 8개 화면 라우트 (5분)
4. `Meta::Config / HttpClient / FacebookOAuth / ThreadsOAuth` 4 클래스 복사 (3분)
5. Meta 콘솔에서 앱 생성 + use case 2개 추가 + 콜백 URL 6개 등록 + 테스터 등록·수락 (15분)
6. `.env` 채우기 + `cloudflared tunnel` 띄우기 (2분)
7. Threads/Instagram Connect 버튼 클릭 → 동의 화면 → callback → DB 확인 (2분)
8. **"기존 게시물 동기화"** 버튼 클릭 → 분석 대시보드 차오르는 것 확인 (1분)

체크리스트가 30분 안에 끝난다면 가이드를 잘 따라온 것입니다. Meta 콘솔 부분에서 막힌다면 5절을 다시 읽어보세요 — 거기에 우리가 부딪힌 모든 함정을 적어두었습니다.

---

**문서 끝**
