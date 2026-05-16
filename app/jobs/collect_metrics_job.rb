class CollectMetricsJob < ApplicationJob
  queue_as :default
  class_attribute :metrics_collector_factory, default: -> { Meta::MetricsCollector.new }

  def perform(publication_id)
    publication = PostPublication.find(publication_id)
    return unless publication.published?

    attrs = metrics_collector_factory.call.collect!(publication)
    publication.post_metrics.find_or_create_by!(captured_at: attrs.delete(:captured_at)) do |metric|
      metric.assign_attributes(attrs)
    end
  rescue => error
    publication&.post&.user&.failure_logs&.create!(
      post: publication.post,
      post_publication: publication,
      area: "metrics",
      message: error.message
    )
  end
end
