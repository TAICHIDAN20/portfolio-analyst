module ApplicationHelper
  def format_usd(amount)
    number_to_currency(amount.to_d, unit: "$", precision: 2)
  end

  def format_crypto_quantity(quantity)
    number_with_precision(quantity.to_d, precision: 8, strip_insignificant_zeros: true)
  end

  def pnl_badge_class(amount)
    return "bg-success-subtle text-success-emphasis border border-success-subtle" if amount.to_d > 0
    return "bg-danger-subtle text-danger-emphasis border border-danger-subtle" if amount.to_d < 0

    "bg-secondary-subtle text-secondary-emphasis border border-secondary-subtle"
  end

  def pnl_text_class(amount)
    return "text-success fw-semibold" if amount.to_d > 0
    return "text-danger fw-semibold" if amount.to_d < 0

    "text-muted fw-semibold"
  end

  def format_signed_usd(amount)
    val = amount.to_d
    prefix = val > 0 ? "+" : ""
    "#{prefix}#{format_usd(val)}"
  end

  def format_signed_pct(pct)
    val = pct.to_d
    prefix = val > 0 ? "+" : ""
    "#{prefix}#{number_with_precision(val, precision: 2)}%"
  end

  def risk_badge_class(score)
    s = score.to_i
    return "bg-danger text-white" if s >= 70
    return "bg-warning text-dark" if s >= 40

    "bg-success text-white"
  end

  def diversification_badge_class(score)
    s = score.to_i
    return "bg-success text-white" if s >= 70
    return "bg-info text-dark" if s >= 40

    "bg-warning text-dark"
  end
end
