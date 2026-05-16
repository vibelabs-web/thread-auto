class PublishPostJob < ApplicationJob
  queue_as :default

  def perform(post_id)
    post = Post.find(post_id)
    post.with_lock do
      post.update!(status: "publishing") unless post.published?
    end

    post.post_publications.where(status: "scheduled").find_each do |publication|
      PublishPublicationJob.perform_now(publication.id)
    end

    post.reload
    next_status = post.post_publications.all?(&:published?) ? "published" : "failed"
    post.update!(status: next_status, published_at: Time.current)
  end
end
