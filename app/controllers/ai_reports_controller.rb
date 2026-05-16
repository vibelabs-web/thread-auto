class AiReportsController < ApplicationController
  def index
    @reports = current_user.ai_reports.order(created_at: :desc)
  end

  def show
    @report = current_user.ai_reports.find(params[:id])
  end

  def create
    @report = Ai::ReportGenerator.new(current_user, report_type: params[:report_type].presence || "weekly").generate!
    redirect_to @report, notice: "AI report generated."
  end
end
