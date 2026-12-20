require "test_helper"

class StoreTest < ActiveSupport::TestCase
  test "auto-generates unique slugs from store name" do
    s1 = Store.create!(name: "Café Central")
    s2 = Store.create!(name: "Café Central")

    assert_equal "cafe-central", s1.slug
    assert s2.slug.start_with?("cafe-central-")
    assert_not_equal s1.slug, s2.slug
  end

  test "effective_mercado_pago_pos_id prefers store-specific pos id over global env" do
    assert_equal "BAR_POS_01", stores(:bar_store).effective_mercado_pago_pos_id
    MercadoPagoConfig.stubs(:pos_id).returns("GLOBAL_POS_99")
    assert_equal "GLOBAL_POS_99", stores(:foo_store).effective_mercado_pago_pos_id
  end

  test "user signup automatically creates a store and syncs name on owner edit" do
    user = User.create!(
      comercio: "Panadería Sur",
      nombre: "Marta",
      username: "marta_sur",
      email: "marta@sur.com",
      password: "secret",
      password_confirmation: "secret"
    )

    assert user.owner?
    assert_not_nil user.store
    assert_equal "Panadería Sur", user.store.name

    user.update!(comercio: "Panadería Sur Central")
    assert_equal "Panadería Sur Central", user.store.reload.name
  end

  test "StoreScoped automatically assigns Current.store on create" do
    Current.store = stores(:bar_store)
    card = Card.create!(card_number: "88776655", first_name: "Ana", last_name: "Sol")
    assert_equal stores(:bar_store), card.store
  ensure
    Current.reset
  end
end
