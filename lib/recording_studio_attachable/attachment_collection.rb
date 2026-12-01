# frozen_string_literal: true

require "active_support/message_verifier"

module RecordingStudioAttachable
  class AttachmentCollection
    STALE_FORM = "This form is out of date. Reload the page and try again."
    GONE = "One of these is gone. Reload the page and try again."
    SORTABLE_MISSING = "sortable: true needs the parent to respond to recording_studio_orderable_reorder!. This parent does not."
    ORDERABLE_ALLOWS = "The parent must allow RecordingStudioAttachable::Attachment in Orderable allows, or omit allows."
    EMPTY_MESSAGES = {
      images: "No images yet.",
      files: "No files yet.",
      attachments: "Nothing here yet."
    }.freeze

    Field = Data.define(:key, :label, :column, :blank, :control)
    FIELDS = {
      caption: Field.new(:caption, "Caption", :caption, :clear, :text),
      credit: Field.new(:credit, "Credit", :credit, :clear, :text),
      alt_text: Field.new(:alt_text, "Alt text", :alt_text, :clear, :text),
      name: Field.new(:name, "Name", :name, :keep, :text),
      description: Field.new(:description, "Description", :description, :clear, :area)
    }.freeze
    ASSOCIATIONS = { images: :images, attachments: :all, files: :files }.freeze
    ROW_KEYS = %i[recording_id order name description caption credit alt_text].freeze

    Row = Data.define(:recording, :order, :values, :member)
    Revision = Data.define(:recording, :changes)

    private_constant :Field, :Revision

    class << self
      def for(recording:, association:, fields:, sortable:, **options)
        build(recording:, association:, fields:, sortable:, **options).tap(&:prepare!)
      end

      def permit(params)
        AttachmentCollectionParams.permit(params)
      end

      def from_params(recording:, params:, **options)
        sheet = AttachmentCollectionParams.editor(params)
        choices = AttachmentCollectionToken.read(sheet[:signed_editor], recording)
        build(
          recording:,
          **AttachmentCollectionToken.apply_sheet(choices, recording, editor_options(options)),
          submitted_rows: sheet[:rows]
        ).tap(&:prepare!)
      end

      def normalize_association(association)
        AttachmentCollectionParams.association(association)
      end

      def normalize_fields(fields)
        AttachmentCollectionParams.fields(fields)
      end

      private

      def editor_options(options)
        options.slice(:items, :remove_label, :remove_path, :orderable_message)
      end

      def build(recording:, association:, fields:, sortable:, **options)
        new(
          recording: recording,
          association: normalize_association(association),
          fields: normalize_fields(fields),
          sortable: ActiveModel::Type::Boolean.new.cast(sortable) == true,
          **options
        )
      end
    end

    attr_reader :recording, :association, :fields, :return_to, :signed_editor, :preview,
                :displays, :default_display, :side_preview, :items_per_view

    def initialize(recording:, association:, fields:, sortable:, **options)
      @recording = recording
      @association = association
      @fields = fields
      @sortable = sortable
      assign_display_options(options)
      @submitted_rows = AttachmentCollectionParams.row_list(options[:submitted_rows])
      @signed_editor = signed_token
    end

    def sortable? = @sortable

    def preview_variant = AttachmentCollectionPreview.variant(preview)

    def natural_preview_variant = AttachmentCollectionPreview.variant(:natural)

    def square_preview? = preview == :square

    def form_id
      "attachment-collection-#{recording.id}"
    end

    def input_name(key)
      "attachment_collection[rows][][#{key}]"
    end

    def revisions
      change_pairs.filter_map { |item, changes| Revision.new(recording: item, changes: changes) }
    end

    private

    def signed_token
      AttachmentCollectionToken.sign(
        recording:, association:, fields: fields.map(&:key), sortable: sortable?, **signed_sheet
      )
    end

    def signed_sheet
      {
        items: @provided_items,
        remove_label: @remove_label,
        remove_path: @remove_path,
        orderable_message: @orderable_message,
        return_to: @return_to
      }
    end
  end

  module AttachmentCollectionSheet
    def empty_message
      @empty_message.presence || AttachmentCollection::EMPTY_MESSAGES.fetch(association)
    end

    def rows
      @rows ||= display_items.each_with_index.map { |item, index| build_row(item, index) }
    end

    def reorder_ids
      return unless sortable?
      return unless @submitted_rows.any? { |row| row.key?(:order) }

      AttachmentCollectionOrder.new(
        child_ids: membership.child_ids,
        recordings: display_members,
        submitted_rows: @submitted_rows
      ).ids
    end

    def prepare!
      ensure_sortable_parent! if sortable?
      rows
      assert_known_rows!
    end

    def remove_label
      @remove_label.presence || "Trash"
    end

    def remove_path
      @remove_path
    end

    private

    def build_row(item, index)
      AttachmentCollection::Row.new(
        recording: item.attachment_recording,
        member: item.member,
        order: sortable? ? index + 1 : nil,
        values: field_values(item.attachment_recording)
      )
    end

    def field_values(item)
      fields.to_h { |field| [field.key, item.recordable.public_send(field.column)] }
    end

    def change_pairs
      AttachmentCollectionChanges.new(
        recordings: display_recordings,
        fields: fields,
        submitted_rows: submitted_rows_for_changes
      ).pairs
    end

    def submitted_rows_for_changes
      AttachmentCollectionLinkedRows.remap(@submitted_rows, display_items)
    end

    def display_recordings
      display_items.map(&:attachment_recording)
    end

    def display_members
      display_items.map(&:member)
    end

    def display_items
      @display_items ||= sortable? ? align_items(source_items) : source_items
    end

    def source_items
      return wrapped_items(@provided_items) unless @provided_items.nil?

      membership.items
    end

    def wrapped_items(list)
      Array(list).map { |item| AttachmentCollectionItem.wrap(item) }
    end

    def align_items(list)
      AttachmentCollectionAligner.new(
        items: list,
        child_ids: membership.child_ids,
        message: membership.orderable_allows_message
      ).items
    end

    def membership
      @membership ||= AttachmentCollectionMembership.new(
        recording:, association:, sortable: sortable?, orderable_message: @orderable_message
      )
    end

    def assign_display_options(options)
      AttachmentCollectionOptions.read(options).each do |key, value|
        instance_variable_set(:"@#{key}", value)
      end
    end

    def ensure_sortable_parent!
      return if recording.respond_to?(:recording_studio_orderable_reorder!)

      raise ArgumentError, AttachmentCollection::SORTABLE_MISSING
    end

    def assert_known_rows!
      known = display_items.map { |item| item.member.id.to_s }
      return if @submitted_rows.all? { |row| row[:recording_id].blank? || known.include?(row[:recording_id].to_s) }

      raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE)
    end
  end

  class AttachmentCollection
    include AttachmentCollectionSheet
  end

  class AttachmentCollectionOptions
    def self.read(options)
      preview_options(options).merge(item_options(options))
    end

    def self.preview_options(options)
      displays = AttachmentCollectionDisplay.choose(options.fetch(:displays, [:list]))
      {
        preview: AttachmentCollectionPreview.choose(options.fetch(:preview, :square)),
        displays: displays,
        default_display: AttachmentCollectionDisplay.choose_default(options[:default_display], displays),
        return_to: options[:return_to],
        side_preview: side_preview?(options),
        items_per_view: AttachmentCollectionItemsPerView.choose(options.fetch(:items_per_view, 1))
      }
    end

    def self.side_preview?(options)
      ActiveModel::Type::Boolean.new.cast(options.fetch(:side_preview, false)) == true
    end

    def self.item_options(options)
      {
        provided_items: options[:items],
        empty_message: options[:empty_message],
        remove_label: options[:remove_label],
        remove_path: options[:remove_path],
        orderable_message: options[:orderable_message]
      }
    end
  end

  class AttachmentCollectionLinkedRows
    def self.remap(rows, items)
      return rows unless linked?(items)

      members = items.index_by { |item| item.member.id.to_s }
      rows.map do |row|
        item = members[row[:recording_id].to_s]
        item ? row.merge(recording_id: item.attachment_recording.id) : row
      end
    end

    def self.linked?(items)
      items.any? { |item| item.member.id.to_s != item.attachment_recording.id.to_s }
    end
  end

  class AttachmentCollectionDisplay
    LABELS = { list: "List", carousel: "Slides", grid: "Grid" }.freeze
    UNKNOWN = "Unknown display: %s. Use :list, :carousel, or :grid."
    MISSING = "displays must be present"
    DEFAULT_OUTSIDE = "default_display %s is not in displays."

    class << self
      def choose(displays)
        list = Array(displays).filter_map(&:presence)
        raise ArgumentError, MISSING if list.empty?

        list.map { |item| known!(item) }.uniq
      end

      def choose_default(default_display, displays)
        return displays.first if default_display.nil?

        key = known!(default_display)
        return key if displays.include?(key)

        raise ArgumentError, format(DEFAULT_OUTSIDE, key.inspect)
      end

      def label(display)
        LABELS.fetch(display)
      end

      private

      def known!(display)
        raise ArgumentError, format(UNKNOWN, display.inspect) if display.blank?

        key = display.to_sym
        raise ArgumentError, format(UNKNOWN, display.inspect) unless LABELS.key?(key)

        key
      end
    end
  end

  class AttachmentCollectionPreview
    VARIANTS = { square: :square_med, natural: :med }.freeze
    UNKNOWN = "Unknown preview: %s. Use :square or :natural."

    class << self
      def choose(preview)
        raise ArgumentError, format(UNKNOWN, preview.inspect) if preview.blank?

        key = preview.to_sym
        raise ArgumentError, format(UNKNOWN, preview.inspect) unless VARIANTS.key?(key)

        key
      end

      def variant(preview)
        VARIANTS.fetch(preview)
      end
    end
  end

  class AttachmentCollectionItemsPerView
    KEYS = %i[mobile tablet desktop].freeze
    INVALID = "items_per_view must be a positive whole number, or mobile, tablet, and desktop counts."
    UNKNOWN_KEY = "Unknown items_per_view key: %s. Use mobile, tablet, or desktop."

    Counts = Data.define(*KEYS)

    class << self
      def choose(value)
        Counts.new(**counts_for(value))
      end

      private

      def counts_for(value)
        return from_hash(value) if value.is_a?(Hash)

        number = whole_number(value)
        raise ArgumentError, INVALID unless number

        KEYS.index_with(number)
      end

      def from_hash(value)
        normalized = value.transform_keys(&:to_sym)
        unknown = normalized.keys - KEYS
        raise ArgumentError, format(UNKNOWN_KEY, unknown.map(&:inspect).join(", ")) if unknown.any?

        KEYS.index_with { |key| count_at(normalized, key) }
      end

      def count_at(normalized, key)
        return 1 unless normalized.key?(key)

        number = whole_number(normalized.fetch(key))
        raise ArgumentError, INVALID unless number

        number
      end

      def whole_number(value)
        return value if value.is_a?(Integer) && value.positive?
        return Integer(value, 10) if value.is_a?(String) && value.match?(/\A[1-9]\d*\z/)

        nil
      end
    end
  end

  class AttachmentCollectionParams
    class << self
      def permit(params)
        parameters = coerce(params)
        parameters.permit(:redirect_mode, :return_to, attachment_collection: collection_keys)
      end

      def editor(params)
        data = indifferent(params)
        nested = data[:attachment_collection]
        return indifferent(nested) if nested.present?

        data
      end

      def association(name)
        raise ArgumentError, "Unknown association: #{name.inspect}" if name.blank?

        key = name.to_sym
        return key if AttachmentCollection::ASSOCIATIONS.key?(key)

        raise ArgumentError, "Unknown association: #{name}"
      end

      def fields(list)
        keys = Array(list).map(&:to_sym)
        raise ArgumentError, "fields must be present" if keys.empty?

        keys.map { |key| AttachmentCollection::FIELDS.fetch(key) { raise ArgumentError, "Unknown field: #{key}" } }
      end

      def row_list(rows)
        Array(rows).map { |row| indifferent(row) }
      end

      def indifferent(value)
        hash_from(value).with_indifferent_access
      end

      private

      def collection_keys
        [:signed_editor, :redirect_mode, :return_to, { rows: AttachmentCollection::ROW_KEYS }]
      end

      def coerce(params)
        return params if params.is_a?(ActionController::Parameters)

        ActionController::Parameters.new(params)
      end

      def hash_from(value)
        return {} if value.nil?
        return value.to_unsafe_h if value.respond_to?(:to_unsafe_h)
        return value.to_h if value.respond_to?(:to_h)

        {}
      end
    end
  end

  class AttachmentCollectionToken
    PURPOSE = "recording_studio_attachable.attachment_collection"

    class << self
      def sign(recording:, association:, fields:, sortable:, **sheet)
        verifier.generate(payload(recording, association, fields, sortable, sheet))
      end

      def read(token, recording)
        data = payload_hash(verifier.verify(token))
        unless data[:parent_id].to_s == recording.id.to_s
          raise ArgumentError, Copy.t("collection.stale_form", default: AttachmentCollection::STALE_FORM)
        end

        choices(data)
      rescue ActiveSupport::MessageVerifier::InvalidSignature
        raise ArgumentError, Copy.t("collection.stale_form", default: AttachmentCollection::STALE_FORM)
      end

      def apply_sheet(choices, recording, passed)
        refs = choices.delete(:item_refs)
        merged = choices.merge(passed.compact)
        return merged if passed.key?(:items) || refs.nil?

        merged.merge(items: resolve_items(refs, recording))
      end

      def resolve_items(refs, parent)
        AttachmentCollectionSignedItems.resolve_items(refs, parent)
      end

      private

      def choices(data)
        {
          association: AttachmentCollectionParams.association(data[:association]),
          fields: data[:fields],
          sortable: ActiveModel::Type::Boolean.new.cast(data[:sortable]) == true
        }.merge(AttachmentCollectionSignedSheet.choices(data))
      end

      def payload(recording, association, fields, sortable, sheet)
        {
          "parent_id" => recording.id.to_s,
          "association" => association.to_s,
          "fields" => Array(fields).map(&:to_s),
          "sortable" => sortable == true
        }.merge(AttachmentCollectionSignedSheet.payload(sheet))
      end

      def payload_hash(payload)
        raise ArgumentError, Copy.t("collection.stale_form", default: AttachmentCollection::STALE_FORM) unless payload.is_a?(Hash)

        payload.with_indifferent_access
      end

      def verifier
        app = defined?(Rails) ? Rails.application : nil
        return app.message_verifier(PURPOSE) if app.respond_to?(:message_verifier)

        @verifier ||= ActiveSupport::MessageVerifier.new(PURPOSE, digest: "SHA256", serializer: JSON)
      end
    end
  end

  class AttachmentCollectionSignedSheet
    class << self
      def payload(sheet)
        body = {}
        copy_items(body, sheet[:items])
        copy_text(body, "remove_label", sheet[:remove_label])
        copy_text(body, "orderable_message", sheet[:orderable_message])
        AttachmentCollectionSignedPath.write(body, sheet)
        body
      end

      def choices(data)
        picked = {}
        picked[:item_refs] = data[:items] if data.key?(:items)
        copy_choice(picked, :remove_label, data[:remove_label])
        copy_choice(picked, :orderable_message, data[:orderable_message])
        AttachmentCollectionSignedPath.read(picked, data[:remove_path])
        picked
      end

      private

      def copy_items(body, items)
        return if items.nil?

        body["items"] = Array(items).map { |item| item_reference(AttachmentCollectionItem.wrap(item)) }
      end

      def copy_text(body, key, value)
        body[key] = value.to_s if value.present?
      end

      def copy_choice(picked, key, value)
        picked[key] = value if value.present?
      end

      def item_reference(item)
        reference_for(item.member).merge(attachment_reference(item))
      end

      def attachment_reference(item)
        return {} if item.member.id.to_s == item.attachment_recording.id.to_s

        reference_for(item.attachment_recording, prefix: "attachment_")
      end

      def reference_for(recording, prefix: "")
        ref = { "#{prefix}id" => recording.id.to_s }
        gid = global_id_for(recording)
        ref["#{prefix}gid"] = gid if gid
        ref
      end

      def global_id_for(recording)
        raw = global_id_raw(recording)
        raw.to_s.presence if raw
      end

      def global_id_raw(recording)
        return recording.to_global_id if recording.respond_to?(:to_global_id)

        recording.to_gid if recording.respond_to?(:to_gid)
      end
    end
  end

  class AttachmentCollectionSignedPath
    class << self
      def write(body, sheet)
        path = path_payload(sheet)
        body["remove_path"] = path if path
      end

      def read(picked, payload)
        path = restore(payload)
        picked[:remove_path] = path if path
      end

      private

      def path_payload(sheet)
        path = sheet[:remove_path]
        return { "template" => path } if path.is_a?(String) && path.present?
        return unless path.respond_to?(:call)

        paths = snapshot(sheet, path)
        { "paths" => paths } if paths.present?
      end

      def snapshot(sheet, path)
        params = AttachmentFileButton.redirect_params(return_to: sheet[:return_to])
        Array(sheet[:items]).each_with_object({}) do |item, paths|
          remember(paths, item, path, params)
        end
      end

      def remember(paths, item, path, params)
        wrapped = AttachmentCollectionItem.wrap(item)
        paths[wrapped.member.id.to_s] = path.call(row_for(wrapped), params).to_s
      end

      def row_for(item)
        AttachmentCollection::Row.new(
          recording: item.attachment_recording, member: item.member, order: nil, values: {}
        )
      end

      def restore(payload)
        return if payload.blank?

        data = indifferent(payload)
        return snapped(data[:paths]) if data[:paths].present?

        templated(data[:template]) if data[:template].present?
      end

      def snapped(paths)
        lookup = indifferent(paths)
        ->(row, _params) { lookup[row.member.id.to_s] }
      end

      def templated(template)
        ->(row, _params) { fill(template, row) }
      end

      def fill(template, row)
        template.to_s
                .gsub(placeholder("member_id"), row.member.id.to_s)
                .gsub(placeholder("attachment_id"), row.recording.id.to_s)
      end

      def placeholder(name)
        ["%", "{", name, "}"].join
      end

      def indifferent(value)
        return {}.with_indifferent_access unless value.is_a?(Hash)

        value.with_indifferent_access
      end
    end
  end

  class AttachmentCollectionSignedItems
    class << self
      def resolve_items(refs, parent)
        Array(refs).map { |ref| resolve_item(indifferent(ref), parent) }
      end

      private

      def resolve_item(ref, parent)
        member = find_signed(ref, "id", "gid")
        attachment = signed_attachment(ref, member)
        assert_member!(member, parent)
        assert_attachment!(attachment)
        linked_item(member, attachment)
      end

      def signed_attachment(ref, member)
        return member if ref["attachment_id"].blank?

        find_signed(ref, "attachment_id", "attachment_gid")
      end

      def linked_item(member, attachment)
        return member if member.id.to_s == attachment.id.to_s

        AttachmentCollectionItem.new(member: member, attachment_recording: attachment)
      end

      def find_signed(ref, id_key, gid_key)
        recording = signed_recording(ref, id_key, gid_key)
        same = recording && recording.id.to_s == ref[id_key].to_s
        raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE) unless same

        recording
      end

      def signed_recording(ref, id_key, gid_key)
        return locate(ref[gid_key]) if ref[gid_key].present?

        find_recording(ref[id_key])
      end

      def locate(gid)
        GlobalID::Locator.locate(gid)
      rescue ActiveRecord::RecordNotFound
        nil
      end

      def find_recording(id)
        return if id.blank?

        RecordingStudio::Recording.find(id)
      rescue ActiveRecord::RecordNotFound
        nil
      end

      def assert_member!(member, parent)
        return if member_parent_id(member).to_s == parent.id.to_s

        raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE)
      end

      def assert_attachment!(attachment)
        return unless attachment.respond_to?(:recordable_type)
        return if attachment.recordable_type.to_s == "RecordingStudioAttachable::Attachment"

        raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE)
      end

      def member_parent_id(member)
        return member.parent_recording_id if parent_id?(member)

        member.parent_recording.id if parent_recording?(member)
      end

      def parent_id?(member)
        member.respond_to?(:parent_recording_id) && member.parent_recording_id.present?
      end

      def parent_recording?(member)
        member.respond_to?(:parent_recording) && member.parent_recording.present?
      end

      def indifferent(value)
        return {}.with_indifferent_access unless value.is_a?(Hash)

        value.with_indifferent_access
      end
    end
  end

  class AttachmentCollectionItem
    def self.wrap(item)
      if item.is_a?(self)
        item
      elsif item.respond_to?(:member) && item.respond_to?(:attachment_recording) &&
            item.member.present? && item.attachment_recording.present?
        new(member: item.member, attachment_recording: item.attachment_recording)
      else
        new(member: item, attachment_recording: item)
      end
    end

    attr_reader :member, :attachment_recording

    def initialize(member:, attachment_recording:)
      @member = member
      @attachment_recording = attachment_recording
    end
  end

  class AttachmentCollectionMembership
    def initialize(recording:, association:, sortable:, orderable_message: nil)
      @recording = recording
      @association = association
      @sortable = sortable
      @orderable_message = orderable_message
    end

    def items
      @items ||= attachment_items
    end

    def recordings
      items.map(&:attachment_recording)
    end

    def child_ids
      orderable_children.map { |child| child.respond_to?(:id) ? child.id : child }
    end

    def orderable_allows_message
      @orderable_message.presence || AttachmentCollection::ORDERABLE_ALLOWS
    end

    private

    attr_reader :recording, :association

    def attachment_items
      list = loaded.map { |item| AttachmentCollectionItem.wrap(item) }
      @sortable ? orderable_items(list) : newest_first_items(list)
    end

    def loaded
      @loaded ||= Array(query.unpaged)
    end

    def query
      Queries::ForRecording.new(
        recording: recording,
        scope: :direct,
        include_trashed: false,
        kind: AttachmentCollection::ASSOCIATIONS.fetch(association)
      )
    end

    def newest_first_items(list)
      list.sort_by { |item| [item.attachment_recording.created_at, item.attachment_recording.id] }.reverse
    end

    def orderable_items(list)
      AttachmentCollectionAligner.new(items: list, child_ids: child_ids, message: orderable_allows_message).items
    end

    def orderable_children
      Array(recording.recording_studio_orderable_children)
    end
  end

  class AttachmentCollectionChanges
    def initialize(recordings:, fields:, submitted_rows:)
      @recordings = recordings
      @fields = fields
      @submitted_rows = submitted_rows
      @by_id = recordings.index_by { |item| item.id.to_s }
    end

    def pairs
      @submitted_rows.filter_map { |row| pair_for(row) }
    end

    private

    def pair_for(row)
      item = find!(row[:recording_id])
      changes = changes_for(item.recordable, row)
      return if changes.empty?

      [item, changes]
    end

    def find!(recording_id)
      @by_id.fetch(recording_id.to_s) { raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE) }
    end

    def changes_for(attachment, row)
      @fields.each_with_object({}) do |field, changes|
        assign_change(changes, field, attachment, row)
      end
    end

    def assign_change(changes, field, attachment, row)
      return unless row.key?(field.key)

      raw = row[field.key]
      return if keep?(field, attachment.public_send(field.column), raw)

      changes[field.key] = raw
    end

    def keep?(field, current, raw)
      return kept_name?(current, raw) if field.blank == :keep

      omitted_or_same?(current, raw)
    end

    def kept_name?(current, raw)
      raw.nil? || raw == "" || raw == current
    end

    def omitted_or_same?(current, raw)
      return true if raw.nil?

      cleared(raw) == cleared(current)
    end

    def cleared(value)
      value == "" ? nil : value
    end
  end

  class AttachmentCollectionOrder
    def initialize(child_ids:, recordings:, submitted_rows:)
      @child_ids = child_ids
      @recordings = recordings
      @submitted_rows = submitted_rows
    end

    def ids
      submitted = sorted_submissions
      assert_permutation!(submitted)
      spliced = splice(canonical_ids(submitted))
      return if spliced == @child_ids

      spliced
    end

    private

    def sorted_submissions
      @submitted_rows.each_with_index.sort_by { |row, index| [order_number(row, index), index] }.map(&:first)
    end

    def order_number(row, index)
      raw = row[:order]
      return index unless raw.to_s.match?(/\A-?\d+\z/)

      raw.to_i
    end

    def assert_permutation!(submitted)
      left = submitted.map { |row| row[:recording_id].to_s }.tally
      right = @recordings.map { |item| item.id.to_s }.tally
      raise ArgumentError, Copy.t("collection.gone", default: AttachmentCollection::GONE) unless left == right
    end

    def canonical_ids(submitted)
      by_id = @recordings.index_by { |item| item.id.to_s }
      submitted.map { |row| by_id.fetch(row[:recording_id].to_s).id }
    end

    def splice(queue)
      pending = queue.dup
      members = @recordings.map { |item| item.id.to_s }
      @child_ids.map { |id| members.include?(id.to_s) ? pending.shift : id }
    end
  end

  class AttachmentCollectionAligner
    def initialize(items:, child_ids:, message:)
      @items = items
      @child_ids = child_ids
      @message = message
    end

    def items
      raise ArgumentError, @message if missing.any?

      by_id = @items.index_by { |item| item.member.id.to_s }
      @child_ids.filter_map { |id| by_id[id.to_s] }
    end

    private

    def missing
      known = @child_ids.map(&:to_s)
      @items.reject { |item| known.include?(item.member.id.to_s) }
    end
  end

  private_constant :AttachmentCollectionSheet, :AttachmentCollectionPreview, :AttachmentCollectionParams,
                   :AttachmentCollectionToken, :AttachmentCollectionSignedSheet, :AttachmentCollectionSignedPath,
                   :AttachmentCollectionSignedItems, :AttachmentCollectionItem,
                   :AttachmentCollectionAligner,
                   :AttachmentCollectionMembership, :AttachmentCollectionChanges, :AttachmentCollectionOrder
end
