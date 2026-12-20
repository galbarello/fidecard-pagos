class OrderTransaction < ApplicationRecord
  belongs_to :order
  serialize :params, coder: YAML
end
