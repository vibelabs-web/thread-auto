class AccountsController < ApplicationController
  skip_before_action :require_authentication, only: [ :instagram_callback, :threads_callback ]

  def index
    @accounts = current_user.social_accounts.order(:platform)
    @config = Meta::Config.new
  end

  def instagram_start
    redirect_to Meta::FacebookOAuth.new.authorization_url(callback_url: instagram_callback_url, state: oauth_state("instagram")), allow_other_host: true
  rescue Meta::ConfigurationError => error
    log_oauth_failure(error)
    redirect_to accounts_path, alert: error.message
  end

  def instagram_callback
    user = oauth_user!("instagram")
    result = Meta::FacebookOAuth.new.connect_user!(
      user: user,
      code: params.require(:code),
      callback_url: instagram_callback_url
    )
    Array(result).each { |account| ImportPostsJob.perform_now(account.id) if account.respond_to?(:id) }
    session[:user_id] ||= user.id
    redirect_to accounts_path, notice: "Instagram 계정을 연결했습니다. 기존 게시물을 백그라운드에서 가져오고 있어요."
  rescue => error
    log_oauth_failure(error)
    redirect_to accounts_path, alert: "Instagram 연결에 실패했습니다: #{error.message}"
  end

  def threads_start
    redirect_to Meta::ThreadsOAuth.new.authorization_url(callback_url: threads_callback_url, state: oauth_state("threads")), allow_other_host: true
  rescue Meta::ConfigurationError => error
    log_oauth_failure(error)
    redirect_to accounts_path, alert: error.message
  end

  def threads_callback
    user = oauth_user!("threads")
    account = Meta::ThreadsOAuth.new.connect_user!(
      user: user,
      code: params.require(:code),
      callback_url: threads_callback_url
    )
    ImportPostsJob.perform_now(account.id) if account.respond_to?(:id)
    session[:user_id] ||= user.id
    redirect_to accounts_path, notice: "Threads 계정을 연결했습니다. 기존 게시물을 백그라운드에서 가져오고 있어요."
  rescue => error
    log_oauth_failure(error)
    redirect_to accounts_path, alert: "Threads 연결에 실패했습니다: #{error.message}"
  end

  def sync_imports
    accounts = current_user.social_accounts.active
    if accounts.empty?
      redirect_to accounts_path, alert: "먼저 SNS 계정을 연결해주세요."
      return
    end

    accounts.each { |account| ImportPostsJob.perform_now(account.id) }
    redirect_to accounts_path, notice: "#{accounts.size}개 계정의 기존 게시물 동기화를 완료했습니다. 성과 분석 페이지에서 확인하세요."
  end

  def disconnect
    current_user.social_accounts.active.update_all(status: "disconnected", disconnected_at: Time.current)
    redirect_to accounts_path, notice: "모든 계정 연결을 해제했습니다."
  end

  private

  def instagram_callback_url
    "#{oauth_base_url}/accounts/instagram/callback"
  end

  def threads_callback_url
    "#{oauth_base_url}/accounts/threads/callback"
  end

  def oauth_base_url
    ENV.fetch("META_OAUTH_BASE_URL", "http://localhost:3000")
  end

  def oauth_state(platform)
    oauth_verifier.generate({ user_id: current_user.id, platform: platform }, expires_in: 20.minutes)
  end

  def oauth_user!(platform)
    return current_user if signed_in?

    payload = oauth_verifier.verify(params.require(:state)).with_indifferent_access
    raise ActionController::BadRequest, "Invalid OAuth state." unless payload[:platform] == platform

    User.find(payload.fetch(:user_id))
  end

  def oauth_verifier
    Rails.application.message_verifier(:oauth_state)
  end

  def log_oauth_failure(error)
    (current_user || oauth_user_from_state).failure_logs.create!(area: "oauth", message: error.message)
  rescue
    Rails.logger.warn("OAuth failure before user resolution: #{error.message}")
  end

  def oauth_user_from_state
    return if params[:state].blank?

    payload = oauth_verifier.verify(params[:state]).with_indifferent_access
    User.find_by(id: payload[:user_id])
  end
end
