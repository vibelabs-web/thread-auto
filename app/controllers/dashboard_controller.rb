class DashboardController < ApplicationController
  def show
    @accounts = current_user.social_accounts.order(:platform)
    @scheduled_posts = current_user.posts.scheduled.order(:scheduled_at).limit(8)
    @top_posts = current_user.posts.includes(:post_metrics).sort_by(&:engagement_total).reverse.first(10)
    @weekly_posts_count = current_user.posts.this_week.count
    @weekly_views = PostMetric.joins(post_publication: :post).where(posts: { user_id: current_user.id }).where(captured_at: Time.current.all_week).sum(:views)
    @weekly_engagement = PostMetric.joins(post_publication: :post).where(posts: { user_id: current_user.id }).where(captured_at: Time.current.all_week).sum("likes + replies + reposts + quotes + comments + saves + shares")
  end
end
