# frozen_string_literal: true

require "test_helper"

module Fiscal
  class BatchInvoiceImporterTest < ActiveSupport::TestCase
    setup do
      @store = stores(:foo_store)
      @store.update!(cuit: "20301234563", punto_de_venta: 1, arca_environment: "mock")
    end

    test "imports CSV rows and authorizes Factura C vouchers" do
      csv = <<~CSV
        monto,doc_numero,nombre
        12500.00,35111222,Camila Pérez
        8900.50,,Consumidor Final
        4500.00,20301234563,Bar Esquina
      CSV

      res = BatchInvoiceImporter.call(store: @store, csv_content: csv)
      assert res.ok
      assert_equal 3, res.created_count
      assert_equal 0, res.failed_count

      last_three = @store.invoices.authorized.order(id: :desc).limit(3)
      assert_equal 3, last_three.size
    end

    test "rejects empty CSV" do
      res = BatchInvoiceImporter.call(store: @store, csv_content: "   ")
      assert_not res.ok
      assert_equal 0, res.created_count
    end
  end
end
