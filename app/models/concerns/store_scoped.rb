module StoreScoped
  extend ActiveSupport::Concern

  included do
    belongs_to :store

    scope :for_store, ->(store) { where(store_id: store.is_a?(Store) ? store.id : store) }

    before_validation :assign_current_store, on: :create
  end

  private

  def assign_current_store
    self.store ||= Current.store
  end
end
