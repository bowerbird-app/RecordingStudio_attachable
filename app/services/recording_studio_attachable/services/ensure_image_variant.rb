# frozen_string_literal: true

require "digest"

module RecordingStudioAttachable
  module Services
    class EnsureImageVariant < ApplicationService
      def initialize(variant:)
        @blob = variant.blob
        @transformations = variant.variation.transformations
      end

      def call
        found = ready_variant
        return found if found

        with_build_lock do
          found = ready_variant
          return found if found
          return if ImageLimits.over_cap?(blob)

          remove_record
          begin
            built = build_variant
          rescue StandardError => e
            remove_record
            log_failure(e)
            raise
          end

          return built if variant_ready?(built)

          remove_record
          missing = ActiveStorage::FileNotFoundError.new("Image variant file is missing after build")
          log_failure(missing)
          raise missing
        end
      end

      private

      attr_reader :blob, :transformations

      def ready_variant
        variant = fresh_variant
        variant if variant_ready?(variant)
      end

      def fresh_variant
        blob.variant_records.reset
        blob.variant(transformations)
      end

      def build_variant
        if AnimatedSquareCrop.apply?(blob, transformations)
          AnimatedSquareCrop.store(blob, transformations)
          fresh_variant
        else
          fresh_variant.processed
        end
      end

      def variant_ready?(variant)
        image = variant.image
        return false unless image.respond_to?(:attached?) && image.attached?

        image.blob.service.exist?(image.blob.key)
      end

      def remove_record
        digest = ActiveStorage::Variation.wrap(transformations).digest
        blob.variant_records.reset
        record = blob.variant_records.find_by(variation_digest: digest)
        return if record.blank?

        ActiveStorage::Attachment.where(record_type: record.class.polymorphic_name, record_id: record.id).delete_all
        record.delete
        blob.variant_records.reset
      end

      def with_build_lock
        key = Integer(build_lock_key)
        ActiveRecord::Base.with_connection do |connection|
          pg = connection.raw_connection
          pg.exec_params("SELECT pg_advisory_lock($1::bigint)", [key])
          begin
            yield
          ensure
            pg.exec_params("SELECT pg_advisory_unlock($1::bigint)", [key])
          end
        end
      end

      def build_lock_key
        raw = Digest::SHA256.digest("#{blob.id}:#{ActiveStorage::Variation.wrap(transformations).digest}")
        unsigned = raw.unpack1("Q>")
        unsigned -= 1 << 64 if unsigned >= (1 << 63)
        unsigned
      end

      def log_failure(error)
        Rails.logger.error("RecordingStudioAttachable image variant failed: #{error.class}: #{error.message}")
      end
    end
  end
end
