# frozen_string_literal: true

# Configure Devise. For full options see: https://github.com/heartcombo/devise#configuring-models
Devise.setup do |config|
  # The secret key used by Devise. Devise automatically picks a key from
  # Rails credentials, but we allow overriding via environment variable.
  config.secret_key = ENV["DEVISE_SECRET_KEY"] if ENV["DEVISE_SECRET_KEY"].present?

  # Configure the e-mail address shown in Devise::Mailer headers.
  config.mailer_sender = "no-reply@#{Rails.application.config.action_mailer.default_url_options[:host]}"

  # Hotwire/Turbo friendly redirects and error statuses
  config.responder.error_status = :unprocessable_entity
  config.responder.redirect_status = :see_other
end