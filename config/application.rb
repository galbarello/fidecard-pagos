require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Jqueryblog
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    config.autoload_lib(ignore: %w[assets tasks])

    # Default locale for I18n
    config.i18n.default_locale = :es
    config.i18n.available_locales = [ :en, :es ]

    # Disable Active Storage image variant processing (not used by this app)
    config.active_storage.variant_processor = :disabled
  end
end
