module Meta
  class MetricsCollector
    THREADS_METRICS = %w[views likes replies reposts quotes].freeze
    INSTAGRAM_METRICS = %w[reach impressions likes comments saved shares views].freeze

    def initialize(http: HttpClient.new)
      @http = http
    end

    def collect!(publication)
      return threads_metrics(publication) if publication.threads?

      instagram_metrics(publication)
    end

    private

    attr_reader :http

    def threads_metrics(publication)
      payload = http.get(
        "#{Config::THREADS_GRAPH_BASE_URL}/#{publication.remote_post_id}/insights",
        params: { metric: THREADS_METRICS.join(",") },
        token: publication.social_account.access_token
      )
      values = normalize_values(payload)
      base_metric_attrs(publication).merge(
        views: values["views"],
        likes: values["likes"],
        replies: values["replies"],
        reposts: values["reposts"],
        quotes: values["quotes"],
        metadata: { source: "threads_api", raw: payload }
      )
    end

    def instagram_metrics(publication)
      payload = http.get(
        "#{Config::INSTAGRAM_GRAPH_BASE_URL}/#{publication.remote_post_id}/insights",
        params: { metric: INSTAGRAM_METRICS.join(",") },
        token: publication.social_account.access_token
      )
      values = normalize_values(payload)
      base_metric_attrs(publication).merge(
        views: values["views"],
        reach: values["reach"],
        impressions: values["impressions"],
        likes: values["likes"],
        comments: values["comments"],
        saves: values["saved"],
        shares: values["shares"],
        metadata: { source: "instagram_graph_api", raw: payload }
      )
    end

    def base_metric_attrs(publication)
      { captured_at: Time.current.change(sec: 0), metadata: { remote_post_id: publication.remote_post_id } }
    end

    def normalize_values(payload)
      payload.fetch("data", []).to_h do |item|
        value = item.fetch("values", []).last
        [ item.fetch("name"), value.is_a?(Hash) ? value["value"].to_i : item["value"].to_i ]
      end
    end
  end
end
