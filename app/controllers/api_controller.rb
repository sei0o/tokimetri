class ApiController < ActionController::Base
  before_action :authenticate
  rate_limit to: 60, within: 1.minute

  rescue_from SQLite3::Exception, Date::Error, ActionController::ParameterMissing do |e|
    render plain: "error: #{e.message.lines.first}", status: :bad_request
  end

  def index
    @token = token
    @today = today
    @categories = Setting.instance.categories.keys
    @whats = Record.activities.where.not(what: [ nil, "" ]).group(:what).order(count_all: :desc).limit(30).count.keys
    render formats: :text
  end

  def timelog
    to = params[:to].present? ? Date.iso8601(params[:to]) : today
    from = params[:from].present? ? Date.iso8601(params[:from]) : to - 30
    render plain: ReadonlyQuery.run("SELECT * FROM timelog WHERE date BETWEEN ? AND ?", from.iso8601, to.iso8601).to_csv
  end

  def query
    render plain: ReadonlyQuery.run(params.require(:sql)).to_csv
  end

  private

  def token
    params[:token].presence || request.authorization.to_s.delete_prefix("Bearer ")
  end

  def authenticate
    expected = Rails.application.credentials.dig(:api, :token)
    head :unauthorized unless expected.present? && ActiveSupport::SecurityUtils.secure_compare(token, expected)
  end

  def today
    Time.current.in_time_zone(Setting.instance.timezone.presence || "Tokyo").to_date
  end
end
