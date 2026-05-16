class PostsController < ApplicationController
  before_action :set_post, only: [ :show, :edit, :update, :destroy, :publish ]

  def index
    @status = params[:status]
    @platform = params[:platform]
    @posts = current_user.posts.includes(:post_publications).order(created_at: :desc)
    @posts = @posts.where(status: @status) if @status.present?
    @posts = @posts.joins(:post_publications).where(post_publications: { platform: @platform }) if @platform.present?
    @posts = @posts.where("title LIKE :q OR body LIKE :q", q: "%#{params[:q]}%") if params[:q].present?
  end

  def show
  end

  def new
    @post = current_user.posts.build(scheduled_at: 1.hour.from_now.change(sec: 0))
  end

  def create
    @post = current_user.posts.build(post_params)
    assign_status_from_action
    build_publications

    if @post.post_publications.any? && @post.save
      PublishPostJob.perform_now(@post.id) if params[:commit_action] == "publish_now"
      redirect_to @post, notice: post_notice
    else
      @post.errors.add(:base, "선택한 플랫폼 중 하나 이상의 계정을 먼저 연결해주세요.") if @post.post_publications.empty?
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @post.assign_attributes(post_params)
    assign_status_from_action
    @post.post_publications.destroy_all
    build_publications

    if @post.post_publications.any? && @post.save
      PublishPostJob.perform_now(@post.id) if params[:commit_action] == "publish_now"
      redirect_to @post, notice: post_notice
    else
      @post.errors.add(:base, "선택한 플랫폼 중 하나 이상의 계정을 먼저 연결해주세요.") if @post.post_publications.empty?
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @post.destroy
    redirect_to posts_path, notice: "게시물을 삭제했습니다."
  end

  def publish
    @post.update!(status: :scheduled, scheduled_at: Time.current)
    @post.post_publications.update_all(status: "scheduled", scheduled_for: Time.current)
    PublishPostJob.perform_now(@post.id)
    redirect_to @post, notice: "발행을 시작했습니다."
  end

  private

  def set_post
    @post = current_user.posts.find(params[:id])
  end

  def post_params
    params.require(:post).permit(:title, :body, :instagram_caption, :image_url, :scheduled_at)
  end

  def requested_platforms
    Array(params[:platforms]).select { |platform| %w[threads instagram].include?(platform) }
  end

  def assign_status_from_action
    @post.status =
      case params[:commit_action]
      when "save_draft" then "draft"
      when "publish_now" then "scheduled"
      else "scheduled"
      end
    @post.scheduled_at = Time.current if params[:commit_action] == "publish_now"
  end

  def build_publications
    requested_platforms.each do |platform|
      account = current_user.social_accounts.active.find_by(platform: platform)
      next unless account

      @post.post_publications.build(
        platform: platform,
        social_account: account,
        status: @post.draft? ? "draft" : "scheduled",
        scheduled_for: @post.draft? ? nil : @post.scheduled_at
      )
    end
  end

  def post_notice
    return "임시 저장했습니다." if @post.draft?
    return "발행을 큐에 추가했습니다." if params[:commit_action] == "publish_now"

    "예약 저장했습니다."
  end
end
