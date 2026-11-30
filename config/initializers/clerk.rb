credential_keys = [
  Rails.application.credentials.dig(:clerk, :publishable_key).presence,
  Rails.application.credentials.dig(:clerk, :secret_key).presence
]
keys = credential_keys.any? ? credential_keys : [ ENV["CLERK_PUBLISHABLE_KEY"].presence, ENV["CLERK_SECRET_KEY"].presence ]

Clerk.configure do |c|
  c.publishable_key, c.secret_key = keys
  c.logger = Rails.logger
end
