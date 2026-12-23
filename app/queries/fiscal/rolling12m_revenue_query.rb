module Fiscal
  # CQRS-lite read query computing net rolling 12-month authorized invoiced revenue
  # (facturas minus credit notes) in a single conditional-SUM SQL query,
  # backed by Solid Cache with automatic invalidation on Invoice commits.
  class Rolling12mRevenueQuery
    FACTURA_TYPES = %w[factura_c factura_b factura_a].freeze

    def self.cache_key(store_id:, issuer_id:, date: Time.zone.today)
      "fiscal:rolling_12m:v1:store:#{store_id}:issuer:#{issuer_id || 'all'}:#{date.iso8601}"
    end

    def self.invalidate!(store_id:, issuer_id: nil, date: Time.zone.today)
      Rails.cache.delete(cache_key(store_id: store_id, issuer_id: "all", date: date))
      Rails.cache.delete(cache_key(store_id: store_id, issuer_id: issuer_id, date: date)) if issuer_id.present?
    end

    def initialize(store:, issuer: nil, at: nil)
      @store = store
      @issuer = issuer
      @custom_at = at
      @at = at || Time.current
    end

    def call
      return 0.to_d unless defined?(Invoice) && @store.present?
      return compute_uncached if @custom_at.present?

      key = self.class.cache_key(store_id: @store.id, issuer_id: @issuer&.id, date: @at.to_date)
      cached = Rails.cache.fetch(key, expires_in: 10.minutes) do
        format("%.2f", compute_uncached)
      end
      cached.to_d
    end

    private

    def compute_uncached
      window = (@at - 365.days)..@at
      base_scope = scoped_invoices

      facturas_sql = ActiveRecord::Base.sanitize_sql_array([
        "COALESCE(SUM(CASE WHEN invoice_type IN (?) THEN total_amount ELSE 0 END), 0)",
        FACTURA_TYPES
      ])
      credits_sql = "COALESCE(SUM(CASE WHEN invoice_type = 'nota_credito_c' THEN total_amount ELSE 0 END), 0)"

      facturas, credits = base_scope
                          .authorized
                          .where(emitted_at: window)
                          .pick(Arel.sql(facturas_sql), Arel.sql(credits_sql))

      [ (facturas.to_d - credits.to_d).round(2), 0.to_d ].max
    end

    def scoped_invoices
      if @issuer
        if @issuer.primary?
          @store.invoices.where(fiscal_issuer_id: [ @issuer.id, nil ])
        else
          @issuer.invoices
        end
      else
        @store.invoices
      end
    end
  end
end
