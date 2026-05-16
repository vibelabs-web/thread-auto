class PublishPublicationJob < ApplicationJob
  queue_as :default
  class_attribute :publisher_factory, default: -> { Meta::Publisher.new }

  def perform(publication_id)
    publication = PostPublication.find(publication_id)
    return if publication.published?

    publication.with_lock do
      return if publication.published?

      publication.update!(status: "publishing", locked_at: Time.current)
      result = publisher_factory.call.publish!(publication)
      publication.update!(
        status: "published",
        remote_post_id: result.remote_post_id,
        published_at: Time.current,
        locked_at: nil,
        error_code: nil,
        error_message: nil
      )
      CollectMetricsJob.perform_later(publication.id)
    rescue => error
      publication.mark_failed!(error.message)
      publication.post.user.failure_logs.create!(
        post: publication.post,
        post_publication: publication,
        area: "publishing",
        message: error.message
      )
    end
  end
end
