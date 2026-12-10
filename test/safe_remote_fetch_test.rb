# frozen_string_literal: true

require "test_helper"

class SafeRemoteFetchTest < Minitest::Test
  FakeResponse = Struct.new(:body, :code, :headers, :success, keyword_init: true) do
    delegate :[], to: :headers

    def is_a?(klass)
      return success if klass == Net::HTTPSuccess

      super
    end

    def read_body
      yield body.to_s if block_given?
      body
    end
  end

  FakeRedirectResponse = Struct.new(:body, :code, :headers, keyword_init: true) do
    delegate :[], to: :headers

    def is_a?(klass)
      return true if klass == Net::HTTPRedirection

      super
    end

    def read_body
      yield body.to_s if block_given?
      body
    end
  end

  class StreamingResponse
    def initialize(chunks:, content_length: nil, content_type: "application/pdf")
      @chunks = chunks
      @content_length = content_length
      @content_type = content_type
    end

    def is_a?(klass)
      klass == Net::HTTPSuccess
    end

    def [](header)
      case header
      when "content-length" then @content_length
      when "content-type" then @content_type
      end
    end

    def code
      "200"
    end

    def read_body(&)
      @chunks.each(&)
    end
  end

  def test_cross_host_redirect_drops_authorization_case_insensitively
    requests = []
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "302",
      headers: { "location" => "https://cdn.example.test/file" }
    )
    success = FakeResponse.new(body: "bytes", code: "200", headers: { "content-type" => "application/pdf" }, success: true)

    with_public_dns do
      stub_http(lambda { |host, request|
        requests << { host: host, authorization: request["Authorization"], api_key: request["X-Api-Key"] }
        host == "api.example.test" ? redirect : success
      }) do
        result = fetch(
          uri: "https://api.example.test/files/1",
          headers: { "authorization" => "Bearer secret", "X-Api-Key" => "secret-key" },
          allowed_hosts: ["api.example.test", "cdn.example.test"]
        )

        assert_equal "bytes", result.io.read
      end
    end

    assert_equal "Bearer secret", requests.first.fetch(:authorization)
    assert_equal "secret-key", requests.first.fetch(:api_key)
    assert_nil requests.second.fetch(:authorization)
    assert_nil requests.second.fetch(:api_key)
  end

  def test_redirect_to_disallowed_host_is_refused
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "302",
      headers: { "location" => "https://evil.example.test/file" }
    )

    with_public_dns do
      stub_http(->(_host, _request) { redirect }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
        end

        assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_NOT_ALLOWED, error.message
      end
    end
  end

  def test_redirect_to_host_resolving_to_private_ip_is_refused
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "302",
      headers: { "location" => "https://cdn.example.test/file" }
    )
    addresses = {
      "api.example.test" => ["8.8.8.8"],
      "cdn.example.test" => ["127.0.0.1"]
    }

    Resolv.stub(:getaddresses, ->(host) { addresses.fetch(host) }) do
      stub_http(->(_host, _request) { redirect }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(
            uri: "https://api.example.test/file",
            allowed_hosts: ["api.example.test", "cdn.example.test"]
          )
        end

        assert_equal "Remote download host resolves to a private address", error.message
      end
    end
  end

  def test_disallowed_host_is_refused
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://evil.example.test/file", allowed_hosts: ["api.example.test"])
    end

    assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_NOT_ALLOWED, error.message
  end

  def test_private_ip_is_refused
    Resolv.stub(:getaddresses, ->(_host) { ["127.0.0.1"] }) do
      error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
        fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
      end

      assert_equal "Remote download host resolves to a private address", error.message
    end
  end

  def test_ipv4_mapped_and_6to4_addresses_are_refused
    ["::ffff:8.8.8.8", "2002:0808:0808::"].each do |address|
      Resolv.stub(:getaddresses, ->(_host) { [address] }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
        end

        assert_equal "Remote download host resolves to a private address", error.message
      end
    end
  end

  def test_cgnat_address_is_refused
    Resolv.stub(:getaddresses, ->(_host) { ["100.64.0.1"] }) do
      error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
        fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
      end

      assert_equal "Remote download host resolves to a private address", error.message
    end
  end

  def test_localhost_is_refused
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://localhost/file", allowed_hosts: ["localhost"])
    end

    assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_BLOCKED, error.message
  end

  def test_metadata_endpoint_is_refused
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://metadata.google.internal/file", allowed_hosts: ["metadata.google.internal"])
    end

    assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_BLOCKED, error.message
  end

  def test_non_443_port_is_refused
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://api.example.test:8443/file", allowed_hosts: ["api.example.test"])
    end

    assert_equal "Remote download must use port 443", error.message
  end

  def test_http_is_refused
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "http://api.example.test/file", allowed_hosts: ["api.example.test"])
    end

    assert_equal "Remote download must use HTTPS", error.message
  end

  def test_oversize_content_length_is_refused_before_body
    read = false
    response = Object.new
    response.define_singleton_method(:is_a?) { |klass| klass == Net::HTTPSuccess }
    response.define_singleton_method(:[]) { |header| header == "content-length" ? "50" : nil }
    response.define_singleton_method(:code) { "200" }
    response.define_singleton_method(:read_body) do |&block|
      read = true
      block.call("x" * 50)
    end

    with_public_dns do
      stub_http(->(_host, _request) { response }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"], max_bytes: 10)
        end

        assert_equal "Remote file exceeds maximum file size", error.message
        assert_not read
      end
    end
  end

  def test_nil_max_bytes_skips_the_size_cap_and_still_enforces_the_deadline
    ticks = [0.0, 0.1, 61.0]
    response = StreamingResponse.new(chunks: %w[aaaa bbbb], content_type: "text/plain")

    with_public_dns do
      stub_http(->(_host, _request) { response }) do
        Process.stub(:clock_gettime, ->(*) { ticks.shift || 61.0 }) do
          error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
            fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"], max_bytes: nil)
          end

          assert_equal "Remote download timed out", error.message
        end
      end
    end
  end

  def test_nil_max_bytes_downloads_a_file_that_would_exceed_a_numeric_cap
    response = StreamingResponse.new(chunks: ["x" * 50], content_type: "text/plain", content_length: "50")

    with_public_dns do
      stub_http(->(_host, _request) { response }) do
        result = fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"], max_bytes: nil)

        assert_equal 50, result.byte_size
      end
    end
  end

  def test_declared_byte_size_is_refused_before_request
    started = false
    Net::HTTP.stub(:start, lambda { |*|
      started = true
      raise "should not connect"
    }) do
      error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
        fetch(
          uri: "https://api.example.test/file",
          allowed_hosts: ["api.example.test"],
          byte_size: 100,
          max_bytes: 10
        )
      end

      assert_equal "Remote file exceeds maximum file size", error.message
      assert_not started
    end
  end

  def test_byte_cap_stops_a_streaming_download
    response = StreamingResponse.new(chunks: %w[aaaa bbbb cccc], content_type: "text/plain")

    with_public_dns do
      stub_http(->(_host, _request) { response }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"], max_bytes: 6)
        end

        assert_equal "Remote file exceeds maximum file size", error.message
      end
    end
  end

  def test_start_passes_timeouts_and_validated_ip_before_connect
    captured = {}
    success = FakeResponse.new(body: "bytes", code: "200", headers: {}, success: true)

    with_public_dns do
      stub_http(->(_host, _request) { success }, captured_start: captured) do
        fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
      end
    end

    assert_equal true, captured[:use_ssl]
    assert_equal RecordingStudioAttachable::SafeRemoteFetch::OPEN_TIMEOUT, captured[:open_timeout]
    assert_equal RecordingStudioAttachable::SafeRemoteFetch::READ_TIMEOUT, captured[:read_timeout]
    assert_equal RecordingStudioAttachable::SafeRemoteFetch::SSL_TIMEOUT, captured[:ssl_timeout]
    assert_equal RecordingStudioAttachable::SafeRemoteFetch::WRITE_TIMEOUT, captured[:write_timeout]
    assert_equal "8.8.8.8", captured[:ipaddr]
    assert_nil captured[:p_addr]
  end

  def test_environment_https_proxy_is_not_used_and_the_pinned_ip_is_kept
    captured = {}
    success = FakeResponse.new(body: "bytes", code: "200", headers: {}, success: true)
    previous_https_proxy = ENV.fetch("HTTPS_PROXY", nil)
    previous_http_proxy = ENV.fetch("HTTP_PROXY", nil)
    previous_all_proxy = ENV.fetch("ALL_PROXY", nil)

    ENV["HTTPS_PROXY"] = "http://proxy.example.test:8080"
    ENV["HTTP_PROXY"] = "http://proxy.example.test:8080"
    ENV["ALL_PROXY"] = "http://proxy.example.test:8080"
    begin
      with_public_dns do
        stub_http(->(_host, _request) { success }, captured_start: captured) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
        end
      end
    ensure
      restore_env("HTTPS_PROXY", previous_https_proxy)
      restore_env("HTTP_PROXY", previous_http_proxy)
      restore_env("ALL_PROXY", previous_all_proxy)
    end

    assert_nil captured[:p_addr]
    assert_equal "8.8.8.8", captured[:ipaddr]
    assert_equal "api.example.test", captured[:host]
  end

  def test_overall_deadline_stops_a_trickling_download
    ticks = [0.0, 0.1, 61.0]
    response = StreamingResponse.new(chunks: %w[aaaa bbbb], content_type: "text/plain")

    with_public_dns do
      stub_http(->(_host, _request) { response }) do
        Process.stub(:clock_gettime, ->(*) { ticks.shift || 61.0 }) do
          error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
            fetch(uri: "https://api.example.test/file", allowed_hosts: ["api.example.test"])
          end

          assert_equal "Remote download timed out", error.message
        end
      end
    end
  end

  def test_post_redirect_302_follows_as_get_without_body
    requests = []
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "302",
      headers: { "location" => "https://api.example.test/download" }
    )
    success = FakeResponse.new(body: "bytes", code: "200", headers: {}, success: true)

    with_public_dns do
      stub_http(lambda { |_host, request|
        requests << { method: request.method, body: request.body }
        request.path.include?("/start") ? redirect : success
      }) do
        fetch(
          uri: "https://api.example.test/start",
          allowed_hosts: ["api.example.test"],
          http_method: :post,
          body: "remote-arg"
        )
      end
    end

    assert_equal "POST", requests.first.fetch(:method)
    assert_equal "remote-arg", requests.first.fetch(:body)
    assert_equal "GET", requests.second.fetch(:method)
    assert_nil requests.second.fetch(:body)
  end

  def test_post_redirect_307_is_refused
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "307",
      headers: { "location" => "https://api.example.test/download" }
    )

    with_public_dns do
      stub_http(->(_host, _request) { redirect }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(
            uri: "https://api.example.test/start",
            allowed_hosts: ["api.example.test"],
            http_method: :post,
            body: "remote-arg"
          )
        end

        assert_equal "Remote download redirected a write request", error.message
      end
    end
  end

  def test_empty_allow_list_fetches_a_public_https_host
    with_public_dns do
      stub_http(lambda { |_host, _request|
        FakeResponse.new(body: "bytes", code: "200", headers: { "content-type" => "application/pdf" }, success: true)
      }) do
        result = fetch(uri: "https://cdn.example.test/file.pdf", allowed_hosts: [])

        assert_equal "bytes", result.io.read
        assert_equal "application/pdf", result.content_type
      end
    end
  end

  def test_empty_allow_list_refuses_ipv4_compatible_ipv6_hosts
    started = []
    %w[
      https://[::127.0.0.1]/
      https://[::7f00:1]/
      https://[::10.0.0.1]/
      https://[::169.254.169.254]/
    ].each do |uri|
      Resolv.stub(:getaddresses, ->(_host) { raise "should not resolve #{uri}" }) do
        Net::HTTP.stub(:start, lambda { |*|
          started << uri
          raise "should not connect"
        }) do
          error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error, uri) do
            fetch(uri: uri, allowed_hosts: [])
          end

          assert_equal "Remote download host resolves to a private address", error.message, uri
        end
      end
    end

    assert_empty started
  end

  def test_empty_allow_list_refuses_unspecified_and_loopback_ipv6_hosts
    started = []
    %w[
      https://[::]/
      https://[::1]/
    ].each do |uri|
      Resolv.stub(:getaddresses, ->(_host) { raise "should not resolve #{uri}" }) do
        Net::HTTP.stub(:start, lambda { |*|
          started << uri
          raise "should not connect"
        }) do
          error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error, uri) do
            fetch(uri: uri, allowed_hosts: [])
          end

          assert_equal "Remote download host resolves to a private address", error.message, uri
        end
      end
    end

    assert_empty started
  end

  def test_empty_allow_list_refuses_unusual_loopback_ip_host_forms
    started = []
    %w[
      https://2130706433/
      https://0x7f000001/
      https://0177.0.0.1/
      https://127.1/
      https://[::1]/
      https://[::ffff:127.0.0.1]/
    ].each do |uri|
      Net::HTTP.stub(:start, lambda { |*|
        started << uri
        raise "should not connect"
      }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error, uri) do
          fetch(uri: uri, allowed_hosts: [])
        end

        assert_equal "Remote download host resolves to a private address", error.message, uri
      end
    end

    assert_empty started
  end

  def test_empty_allow_list_still_refuses_unsafe_targets
    {
      "http://cdn.example.test/file" => "Remote download must use HTTPS",
      "https://printer.local/file" => RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_BLOCKED,
      "https://files.internal/file" => RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_BLOCKED,
      "https://app.localhost/file" => RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_BLOCKED
    }.each do |uri, message|
      error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
        fetch(uri: uri, allowed_hosts: [])
      end
      assert_equal message, error.message
    end

    ["127.0.0.1", "10.1.1.1", "169.254.1.1", "192.0.2.1", "100.64.1.1", "0.1.2.3",
     "240.1.2.3", "198.51.100.1", "203.0.113.1", "192.0.0.1", "::ffff:192.0.2.1",
     "ff02::1", "2001:db8::1", "100::1", "2001:0:1::1"].each do |address|
      Resolv.stub(:getaddresses, ->(_host) { [address] }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://cdn.example.test/file", allowed_hosts: [])
        end
        assert_equal "Remote download host resolves to a private address", error.message, address
      end
    end
  end

  def test_empty_allow_list_refuses_a_public_name_that_resolves_to_a_private_address
    Resolv.stub(:getaddresses, ->(_host) { ["10.0.0.8"] }) do
      error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
        fetch(uri: "https://cdn.example.test/file", allowed_hosts: [])
      end

      assert_equal "Remote download host resolves to a private address", error.message
    end
  end

  def test_empty_allow_list_refuses_a_redirect_to_a_private_address
    redirect = FakeRedirectResponse.new(
      body: "",
      code: "302",
      headers: { "location" => "https://cdn.example.test/file" }
    )
    addresses = {
      "api.example.test" => ["8.8.8.8"],
      "cdn.example.test" => ["192.168.1.9"]
    }

    Resolv.stub(:getaddresses, ->(host) { addresses.fetch(host) }) do
      stub_http(->(_host, _request) { redirect }) do
        error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
          fetch(uri: "https://api.example.test/file", allowed_hosts: [])
        end

        assert_equal "Remote download host resolves to a private address", error.message
      end
    end
  end

  def test_a_non_empty_list_allows_only_listed_public_hosts
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://other.example.test/file", allowed_hosts: ["cdn.example.test"])
    end
    assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::HOST_NOT_ALLOWED, error.message

    with_public_dns do
      stub_http(lambda { |_host, _request|
        FakeResponse.new(body: "ok", code: "200", headers: { "content-type" => "text/plain" }, success: true)
      }) do
        result = fetch(uri: "https://cdn.example.test/file", allowed_hosts: ["cdn.example.test"])

        assert_equal "ok", result.io.read
      end
    end
  end

  def test_imports_off_refuses_every_host
    error = assert_raises(RecordingStudioAttachable::SafeRemoteFetch::Error) do
      fetch(uri: "https://cdn.example.test/file", allowed_hosts: :none)
    end

    assert_equal RecordingStudioAttachable::SafeRemoteFetch::HostGuard::IMPORTS_OFF, error.message
  end

  private

  def fetch(**attributes)
    max_bytes = attributes.key?(:max_bytes) ? attributes[:max_bytes] : 100
    remote_file = RecordingStudioAttachable::RemoteFile.new(
      uri: attributes.fetch(:uri),
      allowed_hosts: attributes.fetch(:allowed_hosts),
      headers: attributes.fetch(:headers, {}),
      filename: "file.pdf",
      content_type: "application/pdf",
      byte_size: attributes[:byte_size],
      http_method: attributes.fetch(:http_method, :get),
      body: attributes[:body]
    )
    RecordingStudioAttachable::SafeRemoteFetch.call(remote_file, max_bytes: max_bytes)
  end

  def with_public_dns(&)
    Resolv.stub(:getaddresses, ->(_host) { ["8.8.8.8"] }, &)
  end

  def stub_http(responder, captured_start: nil, &)
    Net::HTTP.stub(:start, lambda { |host, _port, p_addr = :ENV, *_rest, **options, &http_block|
      captured_start&.replace(options.merge(p_addr: p_addr, host: host))
      assert_equal true, options[:use_ssl]
      http = Object.new
      http.define_singleton_method(:request) do |request, &request_block|
        response = responder.call(host, request)
        request_block ? request_block.call(response) : response
      end
      http_block.call(http)
    }, &)
  end

  def restore_env(name, previous)
    if previous.nil?
      ENV.delete(name)
    else
      ENV[name] = previous
    end
  end
end
