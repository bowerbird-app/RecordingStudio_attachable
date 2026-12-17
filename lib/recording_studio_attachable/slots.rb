# frozen_string_literal: true

module RecordingStudioAttachable
  # Named places on a parent, such as avatar or gallery.
  # A parent with no slots keeps the untyped attachment list.
  module Slots
    CARDINALITIES = %i[one many].freeze
    NAME_FORMAT = /\A[A-Za-z][A-Za-z0-9_-]*\z/

    module_function

    def validate_declaration!(slots)
      raise ArgumentError, "slots must be a Hash" unless slots.is_a?(Hash)
      raise ArgumentError, "slots must name at least one slot" if slots.empty?

      slots.each_with_object({}) { |(name, config), seen| declare_slot!(seen, name, config) }
      slots
    end

    def declared?(capability_options)
      symbolize(capability_options).key?(:slots)
    end

    def names(capability_options)
      index(capability_options).keys
    end

    def normalize_name(name)
      text = name.to_s.strip
      text.empty? ? nil : text
    end

    # Writes require a declared slot when the parent has slots, and reject a
    # slot when it does not.
    def resolve_write(capability_options, slot:)
      options = symbolize(capability_options)
      name = normalize_name(slot)
      return untyped_write(options, name) unless declared?(options)

      declared_write(options, name)
    end

    # A blank slot on a read is no filter. A named slot still has to be declared.
    def resolve_read(capability_options, slot:)
      return { slot: nil, options: symbolize(capability_options), cardinality: nil } if normalize_name(slot).blank?

      resolve_write(capability_options, slot: slot)
    end

    def one?(capability_options, slot:)
      return false unless declared?(capability_options)

      resolve_write(capability_options, slot: slot)[:cardinality] == :one
    end

    def index(capability_options)
      symbolize(capability_options).fetch(:slots, {}).to_h.each_with_object({}) do |(name, config), map|
        key = normalize_name(name)
        next if key.blank?

        map[key] = config.to_h.symbolize_keys
      end
    end

    def declare_slot!(seen, name, config)
      key = slot_key!(name)
      raise ArgumentError, "slot #{key} is declared more than once" if seen.key?(key)
      raise ArgumentError, "slot #{key} must be a Hash" unless config.is_a?(Hash)

      check_cardinality!(key, cardinality_of(config.to_h.symbolize_keys))
      seen[key] = true
    end

    def slot_key!(name)
      key = normalize_name(name)
      raise ArgumentError, "slot name is blank" if key.blank?
      raise ArgumentError, "slot name #{name.inspect} must match #{NAME_FORMAT.source}" unless NAME_FORMAT.match?(key)

      key
    end

    def check_cardinality!(key, cardinality)
      return cardinality if CARDINALITIES.include?(cardinality)

      raise ArgumentError, "slot #{key} cardinality #{cardinality.inspect} must be :one or :many"
    end

    def untyped_write(options, name)
      raise ArgumentError, "This recordable does not use attachment slots" if name

      { slot: nil, options: options, cardinality: nil }
    end

    def declared_write(options, name)
      raise ArgumentError, "slot is required" if name.blank?

      config = index(options)[name]
      raise ArgumentError, "Unknown slot #{name}" if config.nil?

      { slot: name, options: merge(options, config), cardinality: check_cardinality!(name, cardinality_of(config)) }
    end

    def symbolize(capability_options)
      capability_options.to_h.symbolize_keys
    end

    def merge(options, config)
      options.except(:slots).merge(config.except(:cardinality))
    end

    def cardinality_of(config)
      config.fetch(:cardinality, :many).to_sym
    end
    private_class_method :symbolize, :merge, :cardinality_of, :declare_slot!, :slot_key!, :check_cardinality!,
                         :untyped_write, :declared_write
  end
end
