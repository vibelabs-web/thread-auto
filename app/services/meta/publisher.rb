module Meta
  class Publisher
    Result = Data.define(:remote_post_id)

    def initialize(http: HttpClient.new)
      @http = http
    end

    def publish!(publication)
      validate_publication!(publication)

      if publication.threads?
        publish_threads!(publication)
      else
        publish_instagram!(publication)
      end
    end

    private

    attr_reader :http

    def validate_publication!(publication)
      raise ArgumentError, "Account is not connected" unless publication.social_account.connected?
      raise ArgumentError, "Body is required" if publication.post.body.blank?

      if publication.instagram? && publication.post.image_url.blank?
        raise ArgumentError, "Instagram image URL is required"
      end
    end

    def publish_threads!(publication)
      container = http.post(
        "#{Config::THREADS_GRAPH_BASE_URL}/#{publication.social_account.remote_account_id}/threads",
        params: {
          media_type: "TEXT",
          text: publication.post.body
        },
        token: publication.social_account.access_token
      )
      published = http.post(
        "#{Config::THREADS_GRAPH_BASE_URL}/#{publication.social_account.remote_account_id}/threads_publish",
        params: { creation_id: container.fetch("id") },
        token: publication.social_account.access_token
      )
      Result.new(remote_post_id: published.fetch("id"))
    end

    def publish_instagram!(publication)
      container = http.post(
        "#{Config::INSTAGRAM_GRAPH_BASE_URL}/#{publication.social_account.remote_account_id}/media",
        params: {
          image_url: publication.post.image_url,
          caption: publication.post.instagram_caption.presence || publication.post.body
        },
        token: publication.social_account.access_token
      )
      published = http.post(
        "#{Config::INSTAGRAM_GRAPH_BASE_URL}/#{publication.social_account.remote_account_id}/media_publish",
        params: { creation_id: container.fetch("id") },
        token: publication.social_account.access_token
      )
      Result.new(remote_post_id: published.fetch("id"))
    end
  end
end
