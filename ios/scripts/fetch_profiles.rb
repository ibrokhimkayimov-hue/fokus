# Downloads the active App Store provisioning profiles of the app and its
# Screen Time extensions from App Store Connect (the same API key as the
# upload), so a profile regenerated after a capability change never has to be
# copied into GitHub secrets again. Writes $RUNNER_TEMP/{app,monitor,shield}.mobileprovision
# for each bundle id that has one; the workflow falls back to the secrets for
# the rest.
#
# Usage (CI): ruby ios/scripts/fetch_profiles.rb
require "base64"
require "json"
require "net/http"
require "openssl"

def b64url(bytes)
  Base64.urlsafe_encode64(bytes, padding: false)
end

# The .p8 as pasted into the secret may have lost its line breaks (or carry
# literal "\n"): rebuild a clean PEM from the base64 body. Also saved where
# the upload step's altool looks for it.
def p8_pem
  body = ENV.fetch("ASC_KEY_P8").gsub(/-----(BEGIN|END) PRIVATE KEY-----/, "").gsub(/\\n|\s/, "")
  pem = "-----BEGIN PRIVATE KEY-----\n#{body.scan(/.{1,64}/).join("\n")}\n-----END PRIVATE KEY-----\n"
  dir = File.join(Dir.home, "private_keys")
  Dir.mkdir(dir) unless Dir.exist?(dir)
  File.write(File.join(dir, "AuthKey_#{ENV.fetch("ASC_KEY_ID")}.p8"), pem)
  pem
end

# ES256 JWT for the App Store Connect API (valid 10 minutes).
def token
  key = OpenSSL::PKey.read(p8_pem)
  now = Time.now.to_i
  input = [
    { alg: "ES256", kid: ENV.fetch("ASC_KEY_ID"), typ: "JWT" },
    { iss: ENV.fetch("ASC_ISSUER_ID"), iat: now, exp: now + 600, aud: "appstoreconnect-v1" },
  ].map { |part| b64url(JSON.generate(part)) }.join(".")
  # OpenSSL signs in DER; a JWS wants r and s as two 32-byte numbers.
  der = key.sign(OpenSSL::Digest.new("SHA256"), input)
  r, s = OpenSSL::ASN1.decode(der).value.map { |n| n.value.to_s(2).rjust(32, "\0") }
  "#{input}.#{b64url(r + s)}"
end

TOKEN = token

def get(path)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = Net::HTTP::Get.new(uri)
  req["Authorization"] = "Bearer #{TOKEN}"
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 30) { |http| http.request(req) }
  raise "#{uri.path}: HTTP #{res.code} #{res.body.to_s[0, 300]}" unless res.is_a?(Net::HTTPSuccess)
  JSON.parse(res.body)
end

bundle = ENV.fetch("BUNDLE_ID")
{ "app" => bundle, "monitor" => "#{bundle}.ActivityMonitor", "shield" => "#{bundle}.ShieldConfiguration" }.each do |file, identifier|
  # The filter also matches longer identifiers (the extensions'), so pick the exact one.
  ids = get("/v1/bundleIds?filter%5Bidentifier%5D=#{identifier}&limit=20")["data"]
    .select { |b| b.dig("attributes", "identifier") == identifier }
  if ids.empty?
    warn "#{identifier}: no such bundle id"
    next
  end
  best = get("/v1/bundleIds/#{ids.first["id"]}/profiles?limit=50")["data"]
    .select { |p| p.dig("attributes", "profileType") == "IOS_APP_STORE" && p.dig("attributes", "profileState") == "ACTIVE" }
    .max_by { |p| p.dig("attributes", "expirationDate").to_s }
  if best.nil?
    warn "#{identifier}: no active App Store profile"
    next
  end
  File.binwrite(File.join(ENV.fetch("RUNNER_TEMP"), "#{file}.mobileprovision"), Base64.decode64(best.dig("attributes", "profileContent")))
  puts "#{identifier}: #{best.dig("attributes", "name")} (expires #{best.dig("attributes", "expirationDate")})"
end
