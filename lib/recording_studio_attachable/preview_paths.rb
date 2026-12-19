# frozen_string_literal: true

require "active_support/current_attributes"

module RecordingStudioAttachable
  # Request-local memo for stored variant URLs and the view check that gates them.
  class StoredVariantUrlCache < ActiveSupport::CurrentAttributes
    attribute :urls, :grants

    def self.urls_bucket
      self.urls ||= {}
    end

    def self.grants_bucket
      self.grants ||= {}
    end
  end

  # View-side lookup. Signs only after Authorization.allowed? for this viewer.
  # A caller with no request actor is not a viewer, and the result is nil.
  module PreviewPaths
    ATTACHMENT_TYPE = "RecordingStudioAttachable::Attachment"

    module_function

    def prepare(recordings, variant_name, context, scope: nil)
      missing = unsigned(recordings, variant_name, context)
      return if missing.empty?

      authorized = missing.select { |recording| permitted?(recording, context, scope) }
      urls = sign(authorized, variant_name, context)
      missing.each { |recording| remember(recording, variant_name, context, urls[recording]) }
    end

    def stored_url(recording, variant_name, context)
      return unless signable_recording?(recording)

      prepare([recording], variant_name, context) unless known?(recording, variant_name, context)
      StoredVariantUrlCache.urls_bucket[cache_key(recording, variant_name, context)]
    end

    def unsigned(recordings, variant_name, context)
      signable(recordings).reject { |recording| known?(recording, variant_name, context) }
    end

    def signable(recordings)
      Array(recordings).compact.select { |recording| signable_recording?(recording) }
    end

    def signable_recording?(recording)
      recording.is_a?(ActiveRecord::Base) && recording.recordable_type == ATTACHMENT_TYPE
    end

    def known?(recording, variant_name, context)
      StoredVariantUrlCache.urls_bucket.key?(cache_key(recording, variant_name, context))
    end

    def remember(recording, variant_name, context, url)
      urls = StoredVariantUrlCache.urls_bucket
      urls[cache_key(recording, variant_name, context)] = url
      StoredVariantUrlCache.urls = urls
    end

    def cache_key(recording, variant_name, context)
      [Request.actor_key(Request.viewer(context).last), recording, variant_name.to_sym]
    end

    def sign(recordings, variant_name, context)
      return {} if recordings.empty?

      Request.assign_url_options(context)
      StoredVariantUrls.for(recordings, variant_name, authorized: true)
    end

    def permitted?(recording, context, scope)
      return allowed?(recording, context) if scope.nil?

      scoped_allowed?(recording, context, scope)
    end

    def allowed?(recording, context)
      kind, actor = Request.viewer(context)
      return false unless kind == :request

      key = [Request.actor_key(actor), Request.owner_key(recording)]
      grants = StoredVariantUrlCache.grants_bucket
      return grants[key] if grants.key?(key)

      grants[key] = grant_allowed?(recording, actor, context)
      StoredVariantUrlCache.grants = grants
      grants[key]
    end

    def scoped_allowed?(recording, context, scope)
      kind, actor = Request.viewer(context)
      return false unless kind == :request
      return false unless scope_grant?(scope, actor, context)

      Authorization.viewable_under_scope?(
        recording: recording,
        actor: actor,
        scope: scope,
        capability_options: Request.capability_options(context, recording)
      )
    end

    def scope_grant?(scope, actor, context)
      key = [:scope, Request.actor_key(actor), Request.scope_key(scope)]
      grants = StoredVariantUrlCache.grants_bucket
      return grants[key] if grants.key?(key)

      grants[key] = Authorization.scope_viewable?(
        actor: actor,
        recording: scope,
        capability_options: Request.capability_options(context, scope)
      )
      StoredVariantUrlCache.grants = grants
      grants[key]
    end

    def grant_allowed?(recording, actor, context)
      owner = Authorization.owner_recording_for(recording)
      return false if owner.blank?

      Authorization.allowed?(
        action: :view,
        actor: actor,
        recording: owner,
        capability_options: Request.capability_options(context, recording)
      )
    end

    private_class_method :unsigned, :signable, :signable_recording?, :known?, :remember, :cache_key, :sign,
                         :permitted?, :allowed?, :grant_allowed?, :scoped_allowed?, :scope_grant?
  end

  module PreviewPaths
    # The request viewer and Disk url options for a stored-variant lookup.
    module Request
      module_function

      def viewer(context)
        return [:request, invoke(context, :current_attachable_actor)] if context.respond_to?(:current_attachable_actor, true)

        controller = context.controller if context.respond_to?(:controller)
        return [:request, invoke(controller, :current_attachable_actor)] if controller.respond_to?(:current_attachable_actor, true)

        [:none, nil]
      end

      def actor_key(actor)
        return :anonymous if actor.nil?
        return [actor.class.name, actor.id] if actor.respond_to?(:id)

        actor.object_id
      end

      def owner_key(recording)
        return recording.parent_recording_id if recording.respond_to?(:parent_recording_id)

        recording.respond_to?(:id) ? recording.id : recording.object_id
      end

      def scope_key(scope)
        return scope.id if scope.respond_to?(:id) && scope.id.present?

        scope.object_id
      end

      def capability_options(context, recording)
        return invoke(context, :capability_options_for, recording) if context.respond_to?(:capability_options_for, true)

        controller = context.controller if context.respond_to?(:controller)
        return unless controller.respond_to?(:capability_options_for, true)

        invoke(controller, :capability_options_for, recording)
      end

      def assign_url_options(context)
        return if ActiveStorage::Current.url_options.present?

        request = request_from(context)
        return if request.blank?

        ActiveStorage::Current.url_options = {
          protocol: request.protocol, host: request.host, port: request.port
        }
      end

      def invoke(context, name, argument = nil)
        return context.send(name) if argument.nil?

        context.send(name, argument)
      end

      def request_from(context)
        return context.request if context.respond_to?(:request) && context.request.present?

        controller = context.controller if context.respond_to?(:controller)
        return unless controller.respond_to?(:request)

        controller.request
      end
      private_class_method :invoke, :request_from
    end
  end
end
