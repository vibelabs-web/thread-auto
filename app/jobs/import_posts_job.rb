class ImportPostsJob < ApplicationJob
  queue_as :default
  class_attribute :importer_factory, default: -> { Meta::Importer.new }

  def perform(social_account_id, limit: Meta::Importer::DEFAULT_LIMIT)
    account = SocialAccount.find_by(id: social_account_id)
    return unless account&.connected?

    publications = importer_factory.call.import_for!(account, limit: limit)
    Array(publications).each do |publication|
      next unless publication.respond_to?(:id) && publication.published?

      CollectMetricsJob.perform_now(publication.id)
    end
  rescue => error
    account = SocialAccount.find_by(id: social_account_id)
    account&.user&.failure_logs&.create!(
      area: "import",
      message: error.message,
      metadata: { social_account_id: social_account_id, platform: account.platform }
    )
  end
end
