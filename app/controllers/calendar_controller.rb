class CalendarController < ApplicationController
  def show
    @posts_by_day = current_user.posts.scheduled.order(:scheduled_at).group_by { |post| post.scheduled_at.to_date }
  end
end
