class ApplicationController < ActionController::API
  before_action :authenticate!

  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActionController::ParameterMissing, with: :bad_request

  private

  def authenticate!
    token = request.headers["Authorization"]&.sub(/\ABearer\s+/, "")
    @current_user = User.find_by(api_token: token)
    render_error(:UNAUTHORIZED, "Invalid or missing API token") unless @current_user
  end

  def current_user  = @current_user
  def current_account = @current_account ||= current_user.account

  ERROR_STATUS_MAP = {
    ACCOUNT_CLOSED:     :unprocessable_entity,
    INSUFFICIENT_FUNDS: :unprocessable_entity,
    INVALID_AMOUNT:     :unprocessable_entity,
    CURRENCY_MISMATCH:  :unprocessable_entity,
    DUPLICATE_REQUEST:  :conflict,
    NOT_FOUND:          :not_found,
    VALIDATION_ERROR:   :unprocessable_entity,
    UNAUTHORIZED:       :unauthorized,
    BAD_REQUEST:        :bad_request
  }.freeze

  def handle_result(result)
    if result.success?
      yield result.value
    else
      status = ERROR_STATUS_MAP.fetch(result.error, :unprocessable_entity)
      render_error(result.error, result.message, status)
    end
  end

  def render_error(code, message, status = nil)
    status ||= ERROR_STATUS_MAP.fetch(code, :unprocessable_entity)
    render json: { error: { code: code, message: message } }, status: status
  end

  def not_found
    render_error(:NOT_FOUND, "Resource not found")
  end

  def bad_request(e)
    render_error(:BAD_REQUEST, e.message)
  end
end
