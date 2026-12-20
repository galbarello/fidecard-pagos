class Current < ActiveSupport::CurrentAttributes
  attribute :user, :store

  def user=(user)
    super
    self.store = user&.store
  end
end
