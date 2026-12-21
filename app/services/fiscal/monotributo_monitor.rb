require "yaml"

module Fiscal
  # Monitors rolling 12-month invoiced revenue against ARCA Monotributo category & exclusion ceilings.
  class MonotributoMonitor
    Status = Struct.new(
      :applicable,
      :effective_label,
      :category,
      :category_limit,
      :next_category,
      :suggested_category,
      :top_category,
      :top_limit,
      :max_unit_price_goods,
      :invoiced_12m_total,
      :external_12m_total,
      :rolling_12m_total,
      :pending_amount,
      :projected_total,
      :category_pct,
      :projected_category_pct,
      :remaining_in_category,
      :top_pct,
      :projected_top_pct,
      :remaining_before_exclusion,
      :unit_price_exceeded,
      :alert_level,
      :alert_title,
      :alert_message,
      :requires_confirmation,
      :recategorization_window_open,
      keyword_init: true
    )

    def self.scales
      @scales ||= YAML.load_file(Rails.root.join("config/monotributo_scales.yml"))
    end

    def initialize(store: nil, issuer: nil, pending_amount: 0, max_item_unit_price: 0, at: Time.current)
      @issuer = issuer || store&.primary_fiscal_issuer
      @store = store || @issuer&.store
      @pending_amount = pending_amount.to_d
      @max_item_unit_price = max_item_unit_price.to_d
      @at = at
    end

    def call
      scales = self.class.scales
      categories = scales.fetch("categories")
      category_keys = categories.keys
      top_category = category_keys.last
      top_limit = categories.fetch(top_category).to_d
      max_unit_price = scales.fetch("max_unit_price_goods").to_d

      subject = @issuer || @store
      unless subject&.monotributo?
        return Status.new(
          applicable: false,
          effective_label: scales["effective_label"],
          alert_level: :none,
          requires_confirmation: false,
          recategorization_window_open: false
        )
      end

      category = categories.key?(subject.monotributo_category) ? subject.monotributo_category : category_keys.first
      category_limit = categories.fetch(category).to_d
      next_idx = category_keys.index(category) + 1
      next_category = category_keys[next_idx]

      invoiced_12m = compute_invoiced_12m_total
      external_12m = subject.prior_12m_external_revenue.to_d
      rolling_total = (invoiced_12m + external_12m).round(2)
      projected_total = (rolling_total + @pending_amount).round(2)

      cat_pct = percentage(rolling_total, category_limit)
      proj_cat_pct = percentage(projected_total, category_limit)
      remaining_cat = [ (category_limit - projected_total).round(2), 0.to_d ].max

      top_pct = percentage(rolling_total, top_limit)
      proj_top_pct = percentage(projected_total, top_limit)
      remaining_top = [ (top_limit - projected_total).round(2), 0.to_d ].max

      suggested_category = category_keys.find { |k| categories[k].to_d >= projected_total } || "Excluido"
      unit_price_exceeded = subject.fiscal_activity_type == "goods" && @max_item_unit_price > max_unit_price

      alert_level, alert_title, alert_message, requires_confirmation = evaluate_alert(
        category: category,
        next_category: next_category,
        suggested_category: suggested_category,
        top_category: top_category,
        proj_cat_pct: proj_cat_pct,
        proj_top_pct: proj_top_pct,
        remaining_cat: remaining_cat,
        remaining_top: remaining_top,
        unit_price_exceeded: unit_price_exceeded,
        max_unit_price: max_unit_price
      )

      Status.new(
        applicable: true,
        effective_label: scales["effective_label"],
        category: category,
        category_limit: category_limit,
        next_category: next_category,
        suggested_category: suggested_category,
        top_category: top_category,
        top_limit: top_limit,
        max_unit_price_goods: max_unit_price,
        invoiced_12m_total: invoiced_12m,
        external_12m_total: external_12m,
        rolling_12m_total: rolling_total,
        pending_amount: @pending_amount,
        projected_total: projected_total,
        category_pct: cat_pct,
        projected_category_pct: proj_cat_pct,
        remaining_in_category: remaining_cat,
        top_pct: top_pct,
        projected_top_pct: proj_top_pct,
        remaining_before_exclusion: remaining_top,
        unit_price_exceeded: unit_price_exceeded,
        alert_level: alert_level,
        alert_title: alert_title,
        alert_message: alert_message,
        requires_confirmation: requires_confirmation,
        recategorization_window_open: @at.month == 1 || @at.month == 7
      )
    end

    private

    def compute_invoiced_12m_total
      return 0.to_d unless defined?(Invoice)

      window = (@at - 365.days)..@at
      base_scope = if @issuer
        if @issuer.primary?
          @store.invoices.where(fiscal_issuer_id: [ @issuer.id, nil ])
        else
          @issuer.invoices
        end
      else
        @store.invoices
      end

      invoices = base_scope.authorized.where(emitted_at: window)
      facturas = invoices.facturas.sum(:total_amount).to_d
      credits  = invoices.credit_notes.sum(:total_amount).to_d
      [ (facturas - credits).round(2), 0.to_d ].max
    end

    def percentage(amount, limit)
      return 0.0 if limit <= 0

      ((amount / limit) * 100).round(1).to_f
    end

    def evaluate_alert(category:, next_category:, suggested_category:, top_category:, proj_cat_pct:, proj_top_pct:, remaining_cat:, remaining_top:, unit_price_exceeded:, max_unit_price:)
      if unit_price_exceeded
        return [
          :exclusion_risk,
          "Precio unitario supera tope Monotributo",
          "Un producto supera el precio máximo unitario permitido para bienes ($#{format_ars(max_unit_price)}). Emitir esta factura puede causar exclusión del Monotributo.",
          true
        ]
      end

      if proj_top_pct >= 100.0
        return [
          :exclusion_risk,
          "Peligro de exclusión de Monotributo",
          "Con este monto superás el tope máximo de Categoría #{top_category} (100%+). Correspondería pase al Régimen General (IVA + Ganancias). Consultá con tu contador.",
          true
        ]
      end

      if proj_top_pct >= 90.0
        return [
          :exclusion_risk,
          "Muy cerca del tope máximo de Monotributo (Cat. #{top_category})",
          "Alcanzás el #{proj_top_pct}% del tope máximo de Monotributo. Te quedan $#{format_ars(remaining_top)} antes del riesgo de exclusión al Régimen General.",
          true
        ]
      end

      if proj_cat_pct >= 100.0
        return [
          :category_exceeded,
          "Superás el tope de tu Categoría #{category}",
          "Tu facturación de últimos 12 meses supera Categoría #{category} (#{proj_cat_pct}%). En la próxima recategorización correspondería Categoría #{suggested_category}.",
          false
        ]
      end

      subject = @issuer || @store
      if proj_cat_pct >= subject.monotributo_critical_pct
        target_msg = next_category ? "antes de pasar a Categoría #{next_category}" : "del tope actual"
        return [
          :critical,
          "Atención: #{proj_cat_pct}% de tu Categoría #{category}",
          "Te quedan $#{format_ars(remaining_cat)} disponibles #{target_msg} (últimos 12 meses).",
          false
        ]
      end

      if proj_cat_pct >= subject.monotributo_warn_pct
        target_msg = next_category ? "antes de pasar a Categoría #{next_category}" : "del tope actual"
        return [
          :warning,
          "Aviso preventivo: #{proj_cat_pct}% de tu Categoría #{category}",
          "Llevás acumulado el #{proj_cat_pct}% de tu categoría. Te quedan $#{format_ars(remaining_cat)} #{target_msg}.",
          false
        ]
      end

      [ :none, nil, nil, false ]
    end

    def format_ars(amount)
      format("%.2f", amount.to_d)
    end
  end
end
