require "test_helper"

class UserTest < ActiveSupport::TestCase
  def new_user(attributes = {})
    attributes[:comercio] = "Mi Comercio" unless attributes.key?(:comercio)
    attributes[:nombre] = "Juan Perez" unless attributes.key?(:nombre)
    attributes[:username] = "foo" unless attributes.key?(:username)
    attributes[:email] = "foo@example.com" unless attributes.key?(:email)
    attributes[:password] = "abc123" unless attributes.key?(:password)
    attributes[:password_confirmation] = attributes[:password] unless attributes.key?(:password_confirmation)
    user = User.new(attributes)
    user.valid?
    user
  end

  setup do
    Order.update_all(user_id: nil)
    User.delete_all
  end

  test "valid user" do
    assert new_user.valid?
  end

  test "requires username, comercio, and nombre" do
    assert_equal [ I18n.t("errors.messages.blank") ], new_user(username: "").errors[:username]
    assert_equal [ I18n.t("errors.messages.blank") ], new_user(comercio: "").errors[:comercio]
    assert_equal [ I18n.t("errors.messages.blank") ], new_user(nombre: "").errors[:nombre]
  end

  test "requires password on create" do
    assert_equal [ I18n.t("errors.messages.blank") ], new_user(password: "").errors[:password]
  end

  test "requires well formed email" do
    assert_equal [ I18n.t("errors.messages.invalid") ], new_user(email: "foo@bar@example.com").errors[:email]
  end

  test "validates uniqueness of email" do
    new_user(email: "bar@example.com").save!
    assert_equal [ I18n.t("activerecord.errors.messages.taken") ], new_user(email: "bar@example.com").errors[:email]
  end

  test "validates uniqueness of username" do
    new_user(username: "uniquename").save!
    assert_equal [ I18n.t("activerecord.errors.messages.taken") ], new_user(username: "uniquename").errors[:username]
  end

  test "validates odd characters in username" do
    assert_equal [ "should only contain letters, numbers, or .-_@" ], new_user(username: "odd ^&(@)").errors[:username]
  end

  test "validates password length" do
    assert_equal [ I18n.t("errors.messages.too_short", count: 4) ], new_user(password: "bad").errors[:password]
  end

  test "requires matching password confirmation" do
    user = new_user(password_confirmation: "nonmatching")
    assert user.errors[:password_confirmation].any?
  end

  test "generates password hash and salt on create" do
    user = new_user
    user.save!
    assert user.password_hash
    assert user.password_salt
  end

  test "authenticates by username" do
    user = new_user(username: "foobar", password: "secret")
    user.save!
    assert_equal user, User.authenticate("foobar", "secret")
  end

  test "authenticates by email" do
    user = new_user(email: "foo@bar.com", password: "secret")
    user.save!
    assert_equal user, User.authenticate("foo@bar.com", "secret")
  end

  test "returns nil for bad username" do
    assert_nil User.authenticate("nonexisting", "secret")
  end

  test "returns nil for bad password" do
    new_user(username: "foobar", password: "secret").save!
    assert_nil User.authenticate("foobar", "badpassword")
  end
end
