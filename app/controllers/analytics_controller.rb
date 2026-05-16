class AnalyticsController < ApplicationController
  WEEKDAY_LABELS = %w[일 월 화 수 목 금 토].freeze
  LENGTH_BUCKETS = [
    { label: "짧음 (~80자)",      max: 80 },
    { label: "보통 (81~200자)",   max: 200 },
    { label: "긴 글 (201~400자)", max: 400 },
    { label: "장문 (401자~)",     max: Float::INFINITY }
  ].freeze

  def show
    @platform = params[:platform].presence

    publications = current_user.posts.joins(:post_publications)
                               .merge(PostPublication.where(status: "published"))
                               .pluck("post_publications.id")
    @publications = PostPublication.where(id: publications)
                                   .includes(:post, :post_metrics)
    @publications = @publications.where(platform: @platform) if @platform
    @publications = @publications.to_a

    @latest_metrics_by_pub = @publications.to_h { |pub| [pub.id, pub.post_metrics.max_by(&:captured_at)] }
    @rated_pubs = @publications.select { |pub| @latest_metrics_by_pub[pub.id] }

    @recent_metrics = PostMetric.joins(post_publication: :post)
                                .where(posts: { user_id: current_user.id })
                                .then { |s| @platform ? s.where(post_publications: { platform: @platform }) : s }
                                .includes(post_publication: :post)
                                .order(captured_at: :desc)
                                .limit(20)

    compute_kpis
    compute_platform_breakdown
    compute_weekday_breakdown
    compute_hour_breakdown
    compute_engagement_type_breakdown
    compute_length_breakdown
    compute_top_and_bottom
  end

  private

  def compute_kpis
    @kpi_publications = @publications.size
    @kpi_views        = @rated_pubs.sum { |p| @latest_metrics_by_pub[p.id].views.to_i }
    @kpi_likes        = @rated_pubs.sum { |p| @latest_metrics_by_pub[p.id].likes.to_i }
    @kpi_engagement   = @rated_pubs.sum { |p| engagement_total(@latest_metrics_by_pub[p.id]) }
    rates = @rated_pubs.map { |p| @latest_metrics_by_pub[p.id].engagement_rate.to_f }
    @kpi_avg_engagement_rate = rates.any? ? (rates.sum / rates.size) : 0.0
    @kpi_max_views = @rated_pubs.map { |p| @latest_metrics_by_pub[p.id].views.to_i }.max.to_i
    @kpi_median_views = median(@rated_pubs.map { |p| @latest_metrics_by_pub[p.id].views.to_i })
  end

  def compute_platform_breakdown
    groups = @rated_pubs.group_by(&:platform)
    @platform_breakdown = %w[threads instagram].filter_map do |platform|
      pubs = groups[platform] || []
      next nil if pubs.empty?

      metrics = pubs.map { |p| @latest_metrics_by_pub[p.id] }
      views = metrics.sum { |m| m.views.to_i }
      likes = metrics.sum { |m| m.likes.to_i }
      engagement = metrics.sum { |m| engagement_total(m) }
      rates = metrics.map { |m| m.engagement_rate.to_f }
      {
        platform: platform,
        count: pubs.size,
        views: views,
        likes: likes,
        engagement: engagement,
        avg_rate: rates.any? ? rates.sum / rates.size : 0.0,
        avg_views: pubs.any? ? views.fdiv(pubs.size).round : 0
      }
    end
  end

  def compute_weekday_breakdown
    grouped = @rated_pubs.group_by { |pub| (pub.published_at || pub.post.published_at)&.wday }.compact
    @weekday_breakdown = (0..6).map do |wday|
      pubs = grouped[wday] || []
      metrics = pubs.map { |p| @latest_metrics_by_pub[p.id] }
      rates = metrics.map { |m| m.engagement_rate.to_f }
      views = metrics.sum { |m| m.views.to_i }
      {
        wday: wday,
        label: WEEKDAY_LABELS[wday],
        count: pubs.size,
        avg_rate: rates.any? ? rates.sum / rates.size : 0.0,
        avg_views: pubs.any? ? views.fdiv(pubs.size).round : 0
      }
    end
  end

  def compute_hour_breakdown
    grouped = @rated_pubs.group_by { |pub| (pub.published_at || pub.post.published_at)&.hour }.compact
    @hour_breakdown = (0..23).map do |hour|
      pubs = grouped[hour] || []
      metrics = pubs.map { |p| @latest_metrics_by_pub[p.id] }
      rates = metrics.map { |m| m.engagement_rate.to_f }
      {
        hour: hour,
        count: pubs.size,
        avg_rate: rates.any? ? rates.sum / rates.size : 0.0
      }
    end
  end

  def compute_engagement_type_breakdown
    totals = { likes: 0, replies: 0, reposts: 0, quotes: 0, comments: 0, saves: 0, shares: 0 }
    @rated_pubs.each do |pub|
      m = @latest_metrics_by_pub[pub.id]
      totals[:likes]    += m.likes.to_i
      totals[:replies]  += m.replies.to_i
      totals[:reposts]  += m.reposts.to_i
      totals[:quotes]   += m.quotes.to_i
      totals[:comments] += m.comments.to_i
      totals[:saves]    += m.saves.to_i
      totals[:shares]   += m.shares.to_i
    end
    total = totals.values.sum
    labels = { likes: "좋아요", replies: "답글", reposts: "리포스트", quotes: "인용", comments: "댓글", saves: "저장", shares: "공유" }
    @engagement_type_breakdown = totals.map { |k, v| { key: k, label: labels[k], value: v, share: total.zero? ? 0 : v * 100.0 / total } }
                                       .reject { |row| row[:value].zero? }
                                       .sort_by { |row| -row[:value] }
    @engagement_type_total = total
  end

  def compute_length_breakdown
    buckets = LENGTH_BUCKETS.map { |b| b.merge(pubs: []) }
    @rated_pubs.each do |pub|
      length = pub.post.body.to_s.length
      bucket = buckets.find { |b| length <= b[:max] }
      bucket[:pubs] << pub
    end
    @length_breakdown = buckets.map do |b|
      metrics = b[:pubs].map { |p| @latest_metrics_by_pub[p.id] }
      rates = metrics.map { |m| m.engagement_rate.to_f }
      views = metrics.sum { |m| m.views.to_i }
      {
        label: b[:label],
        count: b[:pubs].size,
        avg_rate: rates.any? ? rates.sum / rates.size : 0.0,
        avg_views: b[:pubs].any? ? views.fdiv(b[:pubs].size).round : 0
      }
    end
  end

  def compute_top_and_bottom
    sorted = @rated_pubs.sort_by { |p| -@latest_metrics_by_pub[p.id].engagement_rate.to_f }
    @top_pubs = sorted.first(5)
    @bottom_pubs = sorted.last(5).reverse
  end

  def engagement_total(metric)
    return 0 unless metric

    [ metric.likes, metric.replies, metric.reposts, metric.quotes,
      metric.comments, metric.saves, metric.shares ].map(&:to_i).sum
  end

  def median(values)
    return 0 if values.empty?

    sorted = values.sort
    mid = sorted.size / 2
    sorted.size.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
  end
end
