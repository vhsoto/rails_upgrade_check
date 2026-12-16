require_relative 'boot'
module LegacyApp
  class Application < Rails::Application
    config.load_defaults 5.1
  end
end
