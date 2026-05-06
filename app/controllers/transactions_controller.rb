class TransactionsController < ApplicationController
  before_action :ensure_account_exists!

  def index
    result = CursorPaginator.call(
      scope: current_account.transactions.order(id: :desc),
      cursor: params[:cursor],
      limit: params[:limit]
    )

    render json: {
      data: result.records.map { |t| TransactionPresenter.new(t) },
      has_more: result.has_more,
      next_cursor: result.next_cursor
    }
  end

  private

  def ensure_account_exists!
    render_error(:NOT_FOUND, "No account found") unless current_user.account
  end
end
