# frozen_string_literal: true

module Fiscal
  # Imports a CSV of completed sales (monto, doc_numero, nombre) and authorizes
  # Factura C vouchers in batch for a Store's primary fiscal issuer.
  class BatchInvoiceImporter
    Result = Data.define(:ok, :created_count, :failed_count, :errors)

    MAX_ROWS = 100

    def self.call(store:, csv_content:, confirm_exclusion_risk: false)
      new(store: store, csv_content: csv_content, confirm_exclusion_risk: confirm_exclusion_risk).call
    end

    def initialize(store:, csv_content:, confirm_exclusion_risk: false)
      @store = store
      @csv_content = csv_content.to_s
      @confirm_exclusion_risk = confirm_exclusion_risk
    end

    def call
      return fail_result("El archivo CSV está vacío.") if @csv_content.strip.blank?
      return fail_result("Configurá tu CUIT y Punto de Venta en Panel Fiscal antes de importar.") unless @store.fiscal_configured?

      rows = parse_rows
      return fail_result("No se encontraron filas válidas en el CSV.") if rows.empty?
      return fail_result("El límite máximo por lote es de #{MAX_ROWS} comprobantes.") if rows.size > MAX_ROWS

      issuer = @store.primary_fiscal_issuer
      total_batch_amount = rows.sum { |r| r[:amount] }
      max_unit = rows.map { |r| r[:amount] }.max || 0.to_d
      monitor = Fiscal::MonotributoMonitor.new(
        issuer: issuer,
        pending_amount: total_batch_amount,
        max_item_unit_price: max_unit
      ).call

      if monitor.requires_confirmation && !@confirm_exclusion_risk
        return fail_result("El lote supera el tope de Monotributo / exclusión. Confirmá la casilla de advertencia para continuar.")
      end

      gateway = Fiscal::GatewayFactory.for(issuer)
      created = 0
      errors = []

      rows.each_with_index do |row, idx|
        unless @store.entitlements.can_emit_invoice?
          errors << "Fila #{idx + 2}: se alcanzó el límite mensual de Facturas C de tu plan."
          break
        end

        gateway.authorize!(
          issuer: issuer,
          invoice_type: "factura_c",
          total_amount: row[:amount],
          customer_doc_type: row[:doc_type],
          customer_doc_number: row[:doc_number],
          customer_name: row[:name]
        )
        created += 1
      rescue Fiscal::ArcaLiveGateway::Error => e
        errors << "Fila #{idx + 2}: #{e.message}"
      end

      Result.new(ok: created > 0 && errors.empty?, created_count: created, failed_count: errors.size, errors: errors)
    end

    private

    def parse_rows
      lines = @csv_content.encode("UTF-8", invalid: :replace, undef: :replace).split(/\r?\n/).reject(&:blank?)
      return [] if lines.size < 2

      separator = lines.first.include?(";") && !lines.first.include?(",") ? ";" : ","
      headers = split_csv_line(lines.first, separator).map { |h| h.strip.downcase }

      lines.drop(1).filter_map do |line|
        values = split_csv_line(line, separator)
        raw = headers.each_with_index.with_object({}) { |(h, i), acc| acc[h] = values[i] }

        raw_amount = raw["monto"] || raw["amount"] || raw["importe"]
        amount = raw_amount.to_s.tr(",", ".").to_d
        next if amount <= 0

        doc = (raw["doc_numero"] || raw["dni"] || raw["cuit"]).to_s.gsub(/\D/, "").presence
        name = (raw["nombre"] || raw["cliente"]).to_s.strip.presence || "Consumidor Final"
        doc_type = if doc.nil?
          99
        elsif doc.length == 11
          80
        else
          96
        end

        { amount: amount.round(2), doc_type: doc_type, doc_number: doc, name: name }
      end
    end

    def split_csv_line(line, separator)
      fields = []
      current = +""
      in_quotes = false
      i = 0

      while i < line.length
        ch = line[i]
        if ch == '"'
          if in_quotes && line[i + 1] == '"'
            current << '"'
            i += 1
          else
            in_quotes = !in_quotes
          end
        elsif ch == separator && !in_quotes
          fields << current
          current = +""
        else
          current << ch
        end
        i += 1
      end
      fields << current
    end

    def fail_result(message)
      Result.new(ok: false, created_count: 0, failed_count: 1, errors: [ message ])
    end
  end
end
