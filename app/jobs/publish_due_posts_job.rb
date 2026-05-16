class PublishDuePostsJob < ApplicationJob
  queue_as :default

  def perform
    Post.due_for_publishing.find_each do |post|
      PublishPostJob.perform_later(post.id)
    end
  end
end
