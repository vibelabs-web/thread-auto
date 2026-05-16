module Meta
  # 연결된 SocialAccount의 본인 게시물을 외부 API로부터 가져와 Post + PostPublication으로 영구 저장.
  # 같은 remote_post_id가 이미 임포트돼있으면 건너뛴다.
  class Importer
    DEFAULT_LIMIT = 25

    def initialize(http: HttpClient.new)
      @http = http
    end

    # Returns: Array<PostPublication> (이번 호출에서 새로 만들거나 이미 존재해 반환된 publication들)
    def import_for!(account, limit: DEFAULT_LIMIT)
      raise ArgumentError, "Account is not connected" unless account.connected?

      case account.platform
      when "threads"   then import_threads!(account, limit: limit)
      when "instagram" then import_instagram!(account, limit: limit)
      else raise ArgumentError, "Unsupported platform: #{account.platform}"
      end
    end

    private

    attr_reader :http

    def import_threads!(account, limit:)
      payload = http.get(
        "#{Config::THREADS_GRAPH_BASE_URL}/#{account.remote_account_id}/threads",
        params: { fields: "id,media_type,text,permalink,timestamp", limit: limit },
        token: account.access_token
      )

      Array(payload["data"]).filter_map { |item| upsert_threads_post!(account, item) }
    end

    def import_instagram!(account, limit:)
      payload = http.get(
        "#{Config::INSTAGRAM_GRAPH_BASE_URL}/#{account.remote_account_id}/media",
        params: { fields: "id,caption,media_type,media_url,thumbnail_url,permalink,timestamp", limit: limit },
        token: account.access_token
      )

      Array(payload["data"]).filter_map { |item| upsert_instagram_post!(account, item) }
    end

    def upsert_threads_post!(account, item)
      remote_id = item["id"].to_s
      return if remote_id.empty?

      existing = find_existing(account, "threads", remote_id)
      return existing if existing

      text = item["text"].to_s
      published_at = parse_time(item["timestamp"])

      post = account.user.posts.create!(
        title: text.presence&.then { |t| t.gsub(/\s+/, " ").strip[0, 60] } || "Threads 게시물 #{remote_id}",
        body: text.presence || "(텍스트 없음)",
        status: "published",
        published_at: published_at
      )
      post.post_publications.create!(
        platform: "threads",
        social_account: account,
        status: "published",
        remote_post_id: remote_id,
        published_at: published_at
      )
    end

    def upsert_instagram_post!(account, item)
      remote_id = item["id"].to_s
      return if remote_id.empty?

      existing = find_existing(account, "instagram", remote_id)
      return existing if existing

      caption = item["caption"].to_s
      published_at = parse_time(item["timestamp"])
      image_url = item["media_url"].presence || item["thumbnail_url"].presence || "https://placehold.co/600x600?text=Imported"

      post = account.user.posts.create!(
        title: caption.presence&.then { |c| c.gsub(/\s+/, " ").strip[0, 60] } || "Instagram 게시물 #{remote_id}",
        body: caption.presence || "(캡션 없음)",
        instagram_caption: caption,
        image_url: image_url,
        status: "published",
        published_at: published_at
      )
      post.post_publications.create!(
        platform: "instagram",
        social_account: account,
        status: "published",
        remote_post_id: remote_id,
        published_at: published_at
      )
    end

    def find_existing(account, platform, remote_id)
      PostPublication.joins(:post)
                     .where(platform: platform, remote_post_id: remote_id)
                     .where(posts: { user_id: account.user_id })
                     .first
    end

    def parse_time(value)
      return nil if value.blank?
      Time.iso8601(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
