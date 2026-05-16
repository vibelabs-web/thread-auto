class SettingsController < ApplicationController
  def show
    @failure_logs = current_user.failure_logs.order(occurred_at: :desc).limit(30)
  end
end
