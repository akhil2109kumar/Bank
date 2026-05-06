class AccountsController < ApplicationController
  before_action :ensure_account_exists!, only: %i[show close deposit withdraw transfer]

  def show
    render json: AccountPresenter.new(current_account)
  end

  def open
    if current_user.account.present?
      return render_error(:VALIDATION_ERROR, "Account already exists")
    end

    account = current_user.create_account!(currency: params[:currency] || "INR")
    render json: AccountPresenter.new(account), status: :created
  rescue ActiveRecord::RecordInvalid => e
    render_error(:VALIDATION_ERROR, e.message)
  end

  def close
    acct = current_account
    return render_error(:ACCOUNT_CLOSED, "Account is already closed") if acct.closed?

    acct.update!(status: :closed)
    render json: { message: "Account closed", account_number: acct.account_number }
  end

  def deposit
    result = AccountOperations::Deposit.call(
      account: current_account,
      amount_cents: parse_amount(params.require(:amount)),
      currency: params.require(:currency),
      idempotency_key: params.require(:idempotency_key)
    )

    handle_result(result) do |txn|
      render json: TransactionPresenter.new(txn), status: :created
    end
  end

  def withdraw
    result = AccountOperations::Withdraw.call(
      account: current_account,
      amount_cents: parse_amount(params.require(:amount)),
      currency: params.require(:currency),
      idempotency_key: params.require(:idempotency_key)
    )

    handle_result(result) do |txn|
      render json: TransactionPresenter.new(txn), status: :created
    end
  end

  def transfer
    result = AccountOperations::Transfer.call(
      from_account: current_account,
      to_account_number: params.require(:to_account_number),
      amount_cents: parse_amount(params.require(:amount)),
      currency: params.require(:currency),
      idempotency_key: params.require(:idempotency_key)
    )

    handle_result(result) do |transfer|
      render json: TransferPresenter.new(transfer), status: :created
    end
  end

  private

  def ensure_account_exists!
    render_error(:NOT_FOUND, "No account found for this user") unless current_user.account
  end

  def parse_amount(raw)
    cents = (raw.to_d * 100).to_i
    cents
  rescue ArgumentError, TypeError
    -1
  end
end
