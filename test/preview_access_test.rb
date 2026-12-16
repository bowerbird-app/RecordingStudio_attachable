# frozen_string_literal: true

require "test_helper"

class PreviewAccessTest < Minitest::Test
  Gate = Class.new do
    def initialize(open_to_anonymous)
      @open_to_anonymous = open_to_anonymous
    end

    def attachable_available_for?(actor:, action:, recording:)
      action && recording && (actor.present? || @open_to_anonymous)
    end
  end

  def setup
    @original_configuration = RecordingStudioAttachable.instance_variable_get(:@configuration)
    RecordingStudioAttachable.instance_variable_set(:@configuration, RecordingStudioAttachable::Configuration.new)
    @actor = Object.new
  end

  def teardown
    RecordingStudioAttachable.instance_variable_set(:@configuration, @original_configuration)
  end

  def test_a_signed_in_preview_stays_private_without_a_second_role_walk
    calls = []

    decision = with_capability do
      with_accessible(calls) do
        authorize(@actor)
      end
    end

    assert_equal false, decision.public_cache
    assert_equal [@actor], calls
  end

  def test_with_accessible_does_not_leave_authorization_without_allowed
    had_authorization = defined?(RecordingStudioAccessible::Authorization)

    with_accessible([]) { nil }

    if had_authorization
      assert RecordingStudioAccessible::Authorization.respond_to?(:allowed?)
    else
      refute defined?(RecordingStudioAccessible::Authorization)
    end
  end

  def test_a_signed_in_preview_is_public_when_the_anonymous_role_is_allowed
    calls = []
    adapter = lambda do |action:, actor:, recording:, role:|
      calls << actor
      action && recording && role && true
    end

    decision = with_capability do
      authorize(@actor, capability_options: { authorize_with: adapter })
    end

    assert_equal true, decision.public_cache
    assert_equal [@actor, nil], calls
  end

  def test_anonymous_availability_keeps_a_signed_in_preview_private
    calls = []
    adapter = lambda do |action:, actor:, recording:, role:|
      calls << actor
      action && recording && role && true
    end

    decision = with_capability do
      authorize(
        @actor,
        owner: gated_owner(open_to_anonymous: false),
        capability_options: { authorize_with: adapter }
      )
    end

    assert_equal false, decision.public_cache
    assert_equal [@actor, nil], calls
  end

  def test_an_anonymous_preview_reuses_the_first_role_check
    calls = []
    adapter = lambda do |action:, actor:, recording:, role:|
      calls << actor
      actor.nil? && action && recording && role
    end

    decision = with_capability do
      authorize(nil, capability_options: { authorize_with: adapter })
    end

    assert_equal true, decision.public_cache
    assert_equal [nil], calls
  end

  def test_a_hidden_preview_stays_private_without_an_anonymous_role_check
    calls = []
    adapter = lambda do |action:, actor:, recording:, role:|
      calls << [actor, role]
      action && recording && actor.present?
    end

    decision = with_capability do
      RecordingStudioAttachable.configuration.authorize_with = adapter
      RecordingStudioAttachable::Authorization::TrashVisibility.stub(:hidden?, true) do
        authorize(@actor)
      end
    end

    assert_equal false, decision.public_cache
    assert_equal [[@actor, :admin], [@actor, :view]], calls
  end

  private

  def authorize(actor, owner: nil, capability_options: nil)
    RecordingStudioAttachable::Authorization.authorize_preview!(
      recording: attachment(owner || plain_owner),
      actor: actor,
      capability_options: capability_options
    )
  end

  def attachment(owner)
    Struct.new(:recordable_type, :parent_recording).new("RecordingStudioAttachable::Attachment", owner)
  end

  def plain_owner
    Struct.new(:recordable_type, :recordable).new("PreviewAccess::PlainOwner", nil)
  end

  def gated_owner(open_to_anonymous:)
    Struct.new(:recordable_type, :recordable).new(
      "PreviewAccessTest::Gate",
      Gate.new(open_to_anonymous)
    )
  end

  def with_capability(&)
    RecordingStudio.configuration.stub(:capability_enabled?, true, &)
  end

  def with_accessible(calls)
    created_accessible = !defined?(RecordingStudioAccessible)
    created_authorization = !defined?(RecordingStudioAccessible::Authorization)
    install_accessible!
    original = RecordingStudioAccessible::Authorization.method(:allowed?) if
      RecordingStudioAccessible::Authorization.respond_to?(:allowed?)
    RecordingStudioAccessible::Authorization.define_singleton_method(:allowed?) do |actor:, recording:, role:|
      calls << actor
      actor.present? && recording && role
    end
    yield
  ensure
    restore_accessible!(
      original,
      created_authorization: created_authorization,
      created_accessible: created_accessible
    )
  end

  def install_accessible!
    Object.const_set(:RecordingStudioAccessible, Module.new) unless defined?(RecordingStudioAccessible)
    return if defined?(RecordingStudioAccessible::Authorization)

    RecordingStudioAccessible.const_set(:Authorization, Module.new)
  end

  def restore_accessible!(original, created_authorization:, created_accessible:)
    if created_authorization && defined?(RecordingStudioAccessible::Authorization)
      RecordingStudioAccessible.send(:remove_const, :Authorization)
      Object.send(:remove_const, :RecordingStudioAccessible) if created_accessible
    elsif original
      RecordingStudioAccessible::Authorization.define_singleton_method(:allowed?, original)
    end
  end
end
