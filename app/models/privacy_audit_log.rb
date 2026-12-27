# frozen_string_literal: true

class PrivacyAuditLog < ApplicationRecord
  include StoreScoped

  ACTIONS = %w[access_export anonymize].freeze

  validates :subject_type, presence: true
  validates :subject_id, presence: true
  validates :action, inclusion: { in: ACTIONS }
  validates :requested_by, presence: true
end
