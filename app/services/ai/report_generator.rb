module Ai
  class ReportGenerator
    def initialize(user, report_type:)
      @user = user
      @report_type = report_type
    end

    def generate!
      period_start = Date.current.beginning_of_week
      period_end = Date.current.end_of_week
      posts = user.posts.includes(:post_publications, :post_metrics).where(created_at: period_start.beginning_of_day..period_end.end_of_day)

      user.ai_reports.create!(
        report_type: report_type,
        period_start: period_start,
        period_end: period_end,
        platform: "all",
        title: "#{period_start} Weekly SNS Report",
        body: body_for(posts),
        status: "generated",
        generated_at: Time.current
      )
    rescue => error
      user.failure_logs.create!(area: "ai_report", message: error.message)
      raise
    end

    private

    attr_reader :user, :report_type

    def body_for(posts)
      top_post = posts.max_by(&:engagement_total)
      <<~REPORT
        ## Summary

        #{posts.count} posts were reviewed for this period. The best performing content was #{top_post&.title || "not available yet"}.

        ## Patterns

        - Direct educational posts are a good default until more metrics are collected.
        - Reuse posts with high early engagement as Threads follow-ups and Instagram caption variants.
        - Keep Instagram posts image-led and Threads posts text-led.

        ## Next Content Ideas

        1. Share a concrete lesson from this week.
        2. Turn the best post into a short checklist.
        3. Explain one mistake your audience often makes.
        4. Publish a behind-the-scenes note.
        5. Compare two common approaches.
        6. Reframe a low-performing idea with a stronger opening.
        7. Ask a focused audience question.
        8. Turn a comment into a new post.
        9. Summarize a case study.
        10. Preview next week's topic.

        ## Drafts

        Threads: "One thing I would do differently next time: start with the actual bottleneck, not the tool."

        Instagram: "A practical note from this week: the strongest content usually makes one useful point clearly."

        ## Caution

        Keep AI output as a draft. Review every post before publishing.
      REPORT
    end
  end
end
