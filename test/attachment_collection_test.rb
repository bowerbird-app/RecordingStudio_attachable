# frozen_string_literal: true

require "test_helper"
require_relative "../app/queries/recording_studio_attachable/queries/for_recording"

class AttachmentCollectionTest < Minitest::Test
  Parent = Struct.new(:id) do
    def position
      raise "position column"
    end
  end

  Snapshot = Struct.new(:name, :description, :caption, :credit, :alt_text, :original_filename, keyword_init: true)
  Child = Struct.new(:id, :created_at, :recordable, keyword_init: true)

  def test_rows_follow_direct_unpaged_membership
    older = child("older", created_at: Time.utc(2026, 1, 1))
    newer = child("newer", created_at: Time.utc(2026, 2, 1))
    parent = Parent.new("parent-1")

    collection = with_membership([older, newer]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false
      )
    end

    assert_equal(%w[newer older], collection.rows.map { |row| row.recording.id })
    assert_equal "parent-1", @query_kwargs[:recording].id
    assert_equal :direct, @query_kwargs[:scope]
    assert_equal false, @query_kwargs[:include_trashed]
    assert_equal :images, @query_kwargs[:kind]
    assert_equal 2, collection.rows.size
  end

  def test_unpaged_membership_returns_every_child
    children = Array.new(30) { |index| child("image-#{index}", created_at: Time.utc(2026, 1, 1) + index) }
    collection = with_membership(children) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: Parent.new("parent-1"),
        association: :files,
        fields: [:name],
        sortable: false
      )
    end

    assert_equal 30, collection.rows.size
    assert_equal :files, @query_kwargs[:kind]
    assert_equal "image-29", collection.rows.first.recording.id
  end

  def test_requested_fields_omit_alt_text_and_ignore_a_posted_alt_text
    image = child("image-1", caption: "Pier", alt_text: "Old alt")
    collection = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: Parent.new("parent-1"),
        association: :images,
        fields: %i[caption credit],
        sortable: false
      )
    end

    assert_equal %w[Caption Credit], collection.fields.map(&:label)
    refute_includes collection.fields.map(&:key), :alt_text

    saved = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: Parent.new("parent-1"),
        params: {
          signed_editor: collection.signed_editor,
          rows: [{ recording_id: "image-1", caption: "Pier", alt_text: "Sneaky", credit: "" }]
        }
      )
    end

    assert_empty saved.revisions
  end

  def test_title_and_unknown_association_and_empty_fields_raise
    parent = Parent.new("parent-1")

    title_error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:title], sortable: false
      )
    end
    association_error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :photos, fields: [:caption], sortable: false
      )
    end
    empty_error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [], sortable: false
      )
    end

    assert_equal "Unknown field: title", title_error.message
    assert_equal "Unknown association: photos", association_error.message
    assert_equal "fields must be present", empty_error.message
  end

  def test_preview_defaults_to_square_and_natural_uses_med
    parent = Parent.new("parent-1")
    square = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end
    natural = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false, preview: "natural"
      )
    end
    reloaded = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: { signed_editor: natural.signed_editor, rows: [] }
      )
    end

    assert_equal :square, square.preview
    assert_equal :square_med, square.preview_variant
    assert_predicate square, :square_preview?
    assert_equal :natural, natural.preview
    assert_equal :med, natural.preview_variant
    refute_predicate natural, :square_preview?
    assert_equal :square, reloaded.preview
  end

  def test_displays_default_to_the_list_and_stay_out_of_the_signed_token
    parent = Parent.new("parent-1")
    listed = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end
    slides = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false,
        displays: %w[carousel list],
        default_display: "carousel"
      )
    end
    grid = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false,
        displays: [:grid]
      )
    end
    reloaded = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: { signed_editor: slides.signed_editor, rows: [] }
      )
    end

    assert_equal [:list], listed.displays
    assert_equal :list, listed.default_display
    assert_equal %i[carousel list], slides.displays
    assert_equal :carousel, slides.default_display
    assert_equal "Slides", RecordingStudioAttachable::AttachmentCollectionDisplay.label(:carousel)
    assert_equal "List", RecordingStudioAttachable::AttachmentCollectionDisplay.label(:list)
    assert_equal "Grid", RecordingStudioAttachable::AttachmentCollectionDisplay.label(:grid)
    assert_equal false, listed.side_preview
    assert_equal listed.signed_editor, slides.signed_editor
    assert_equal [:grid], grid.displays
    assert_equal :grid, grid.default_display
    assert_equal :square_med, grid.preview_variant
    assert_equal :med, grid.natural_preview_variant
    assert_equal listed.signed_editor, grid.signed_editor
    assert_equal [:list], reloaded.displays
    assert_equal :list, reloaded.default_display
  end

  def test_side_preview_defaults_off_and_stays_out_of_the_signed_token
    parent = Parent.new("parent-1")
    plain = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end
    peek = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false,
        displays: [:carousel],
        side_preview: "true"
      )
    end

    assert_equal false, plain.side_preview
    assert_equal true, peek.side_preview
    assert_equal plain.signed_editor, peek.signed_editor
  end

  def test_items_per_view_defaults_to_one_card_and_stays_out_of_the_signed_token
    parent = Parent.new("parent-1")
    plain = collection_for(parent)
    wide = collection_for(parent, items_per_view: { mobile: 1, tablet: "2", desktop: 3 })
    same = collection_for(parent, items_per_view: 2)

    assert_equal 1, plain.items_per_view.desktop
    assert_equal 1, wide.items_per_view.mobile
    assert_equal 2, wide.items_per_view.tablet
    assert_equal 3, wide.items_per_view.desktop
    assert_equal 2, same.items_per_view.mobile
    assert_equal plain.signed_editor, wide.signed_editor
    assert_equal plain.signed_editor, same.signed_editor
  end

  def test_items_per_view_rejects_zero_and_unknown_widths
    parent = Parent.new("parent-1")
    zero = assert_raises(ArgumentError) { collection_for(parent, items_per_view: 0) }
    unknown = assert_raises(ArgumentError) { collection_for(parent, items_per_view: { phone: 2 }) }

    assert_equal "items_per_view must be a positive whole number, or mobile, tablet, and desktop counts.", zero.message
    assert_equal "Unknown items_per_view key: :phone. Use mobile, tablet, or desktop.", unknown.message
  end

  def test_unknown_display_and_a_default_outside_the_set_raise
    parent = Parent.new("parent-1")
    unknown = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false, displays: [:mosaic]
      )
    end
    missing = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false, displays: []
      )
    end
    outside = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false,
        displays: [:list],
        default_display: :carousel
      )
    end

    assert_equal "Unknown display: :mosaic. Use :list, :carousel, or :grid.", unknown.message
    assert_equal "displays must be present", missing.message
    assert_equal "default_display :carousel is not in displays.", outside.message
  end

  def test_unknown_preview_raises
    parent = Parent.new("parent-1")
    crop = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false, preview: :crop
      )
    end
    blank = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false, preview: nil
      )
    end

    assert_equal "Unknown preview: :crop. Use :square or :natural.", crop.message
    assert_equal "Unknown preview: nil. Use :square or :natural.", blank.message
  end

  def test_sortable_without_reorder_raises_and_does_not_sort_by_created_at
    parent = Parent.new("parent-1")
    error = assert_raises(ArgumentError) do
      with_membership([child("newer", created_at: Time.utc(2026, 2, 1))]) do
        RecordingStudioAttachable::AttachmentCollection.for(
          recording: parent, association: :images, fields: [:caption], sortable: true
        )
      end
    end

    assert_equal(
      "sortable: true needs the parent to respond to recording_studio_orderable_reorder!. This parent does not.",
      error.message
    )
  end

  def test_sortable_false_stays_newest_first_when_the_parent_can_reorder
    older = child("older", created_at: Time.utc(2026, 1, 1))
    newer = child("newer", created_at: Time.utc(2026, 2, 1))
    parent = orderable_parent([older, newer])

    collection = with_membership([older, newer]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end

    assert_equal(%w[newer older], collection.rows.map { |row| row.recording.id })
  end

  def test_sortable_display_follows_orderable_children
    older = child("image-1", created_at: Time.utc(2026, 1, 1))
    newer = child("image-2", created_at: Time.utc(2026, 3, 1))
    parent = orderable_parent([newer, older])

    collection = with_membership([older, newer]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: true
      )
    end

    assert_equal(%w[image-2 image-1], collection.rows.map { |row| row.recording.id })
    assert_equal [1, 2], collection.rows.map(&:order)
  end

  def test_sortable_row_missing_from_orderable_children_raises
    image = child("image-1")
    parent = orderable_parent([])
    error = assert_raises(ArgumentError) do
      with_membership([image]) do
        RecordingStudioAttachable::AttachmentCollection.for(
          recording: parent, association: :images, fields: [:caption], sortable: true
        )
      end
    end

    assert_equal(
      "The parent must allow RecordingStudioAttachable::Attachment in Orderable allows, or omit allows.",
      error.message
    )
  end

  def test_revisions_skip_unchanged_rows_blank_name_and_unsigned_keys
    image = child("image-1", name: "Pier", caption: "Hello", description: "Notes")
    parent = Parent.new("parent-1")
    collection = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: %i[caption name description],
        sortable: false
      )
    end

    saved = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: {
          signed_editor: collection.signed_editor,
          rows: [{
            recording_id: "image-1",
            caption: "",
            name: "",
            description: "Notes",
            alt_text: "Sneaky"
          }]
        }
      )
    end

    assert_equal [{ caption: "" }], saved.revisions.map(&:changes)
    assert_equal "image-1", saved.revisions.first.recording.id
  end

  def test_recording_outside_the_association_raises
    image = child("image-1", caption: "Hello")
    parent = Parent.new("parent-1")
    collection = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end

    error = assert_raises(ArgumentError) do
      with_membership([image]) do
        RecordingStudioAttachable::AttachmentCollection.from_params(
          recording: parent,
          params: {
            signed_editor: collection.signed_editor,
            rows: [{ recording_id: "gone", caption: "Nope" }]
          }
        )
      end
    end

    assert_equal "One of these is gone. Reload the page and try again.", error.message
  end

  def test_tampered_token_and_a_token_for_another_parent_raise
    image = child("image-1")
    parent = Parent.new("parent-1")
    collection = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end
    tampered = collection.signed_editor.sub(/.\z/, collection.signed_editor.end_with?("a") ? "b" : "a")

    tampered_error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: { signed_editor: tampered, rows: [] }
      )
    end
    other_error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: Parent.new("parent-2"),
        params: { signed_editor: collection.signed_editor, rows: [] }
      )
    end

    assert_equal "This form is out of date. Reload the page and try again.", tampered_error.message
    assert_equal "This form is out of date. Reload the page and try again.", other_error.message
  end

  def test_stale_form_and_gone_messages_follow_the_locale
    previous = I18n.available_locales
    I18n.available_locales = Array(previous) | %i[en fr]
    I18n.backend.store_translations(
      :fr,
      {
        recording_studio: {
          attachable: {
            collection: {
              stale_form: "Formulaire périmé.",
              gone: "Un élément a disparu."
            }
          }
        }
      }
    )
    image = child("image-1", caption: "Hello")
    parent = Parent.new("parent-1")
    collection = with_membership([image]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: false
      )
    end
    tampered = collection.signed_editor.sub(/.\z/, collection.signed_editor.end_with?("a") ? "b" : "a")

    I18n.with_locale(:fr) do
      gone = assert_raises(ArgumentError) do
        with_membership([image]) do
          RecordingStudioAttachable::AttachmentCollection.from_params(
            recording: parent,
            params: {
              signed_editor: collection.signed_editor,
              rows: [{ recording_id: "gone", caption: "Nope" }]
            }
          )
        end
      end
      stale = assert_raises(ArgumentError) do
        RecordingStudioAttachable::AttachmentCollection.from_params(
          recording: parent,
          params: { signed_editor: tampered, rows: [] }
        )
      end

      assert_equal "Un élément a disparu.", gone.message
      assert_equal "Formulaire périmé.", stale.message
    end
  ensure
    I18n.available_locales = previous if previous
  end

  def test_splice_replaces_association_slots_and_leaves_other_children
    file_a = child("file-a")
    image_1 = child("image-1", caption: "One")
    file_b = child("file-b")
    image_2 = child("image-2", caption: "Two")
    parent = orderable_parent([file_a, image_1, file_b, image_2])
    collection = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: true
      )
    end

    saved = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: {
          signed_editor: collection.signed_editor,
          rows: [
            { recording_id: "image-2", order: "1", caption: "Two" },
            { recording_id: "image-1", order: "2", caption: "One" }
          ]
        }
      )
    end

    assert_equal %w[file-a image-2 file-b image-1], saved.reorder_ids
    assert_empty saved.revisions
  end

  def test_one_row_without_order_revises_that_image_and_skips_reorder
    image_1 = child("image-1", caption: "One")
    image_2 = child("image-2", caption: "Two")
    parent = orderable_parent([image_1, image_2])
    collection = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: true
      )
    end

    saved = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: {
          signed_editor: collection.signed_editor,
          rows: [{ recording_id: "image-1", caption: "Pier light" }]
        }
      )
    end

    assert_nil saved.reorder_ids
    assert_equal [{ caption: "Pier light" }], saved.revisions.map(&:changes)
    assert_equal "image-1", saved.revisions.first.recording.id
  end

  def test_partial_order_still_raises
    image_1 = child("image-1", caption: "One")
    image_2 = child("image-2", caption: "Two")
    parent = orderable_parent([image_1, image_2])
    collection = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: true
      )
    end

    saved = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: {
          signed_editor: collection.signed_editor,
          rows: [{ recording_id: "image-1", order: "1", caption: "Pier light" }]
        }
      )
    end

    error = assert_raises(ArgumentError) { saved.reorder_ids }

    assert_equal "One of these is gone. Reload the page and try again.", error.message
  end

  def test_reorder_ids_are_nil_when_the_splice_matches_the_current_children
    file_a = child("file-a")
    image_1 = child("image-1")
    file_b = child("file-b")
    image_2 = child("image-2")
    parent = orderable_parent([file_a, image_1, file_b, image_2])
    collection = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent, association: :images, fields: [:caption], sortable: true
      )
    end

    saved = with_membership([image_1, image_2]) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: {
          signed_editor: collection.signed_editor,
          rows: [
            { recording_id: "image-1", order: "1", caption: nil },
            { recording_id: "image-2", order: "2", caption: nil }
          ]
        }
      )
    end

    assert_nil saved.reorder_ids
  end

  def test_empty_messages_and_permit_drop_client_field_lists
    assert_equal "No images yet.", message_for(:images)
    assert_equal "No files yet.", message_for(:files)
    assert_equal "Nothing here yet.", message_for(:attachments)
    assert_equal "Trash", message_collection(:images).remove_label

    permitted = RecordingStudioAttachable::AttachmentCollection.permit(
      ActionController::Parameters.new(
        redirect_mode: "return_to",
        return_to: "/pages/1",
        attachment_collection: {
          signed_editor: "token",
          fields: ["caption"],
          association: "images",
          sortable: true,
          signed_blob_id: "blob",
          rows: [{ recording_id: "1", caption: "A", alt_text: "B", signed_blob_id: "blob" }]
        }
      )
    )

    assert_equal "token", permitted.dig(:attachment_collection, :signed_editor)
    assert_nil permitted.dig(:attachment_collection, :fields)
    assert_nil permitted.dig(:attachment_collection, :association)
    assert_nil permitted.dig(:attachment_collection, :sortable)
    assert_nil permitted.dig(:attachment_collection, :signed_blob_id)
    assert_equal "A", permitted.dig(:attachment_collection, :rows, 0, :caption)
    assert_equal "B", permitted.dig(:attachment_collection, :rows, 0, :alt_text)
    assert_nil permitted.dig(:attachment_collection, :rows, 0, :signed_blob_id)
    assert_equal "return_to", permitted[:redirect_mode]
    assert_equal "/pages/1", permitted[:return_to]
  end

  def test_items_can_point_at_a_different_member_than_the_file
    photo = child("image-1", caption: "Pier light", credit: "Ada", alt_text: "A pier")
    member = child("member-1")
    linked = linked_row(member, photo)
    parent = orderable_parent([member])

    collection = RecordingStudioAttachable::AttachmentCollection.for(
      recording: parent,
      association: :images,
      fields: %i[caption credit alt_text],
      sortable: true,
      items: [linked],
      remove_label: "Remove from here"
    )

    refute_respond_to collection, :placement?
    assert_equal "Remove from here", collection.remove_label
    assert_equal "image-1", collection.rows.first.recording.id
    assert_equal "member-1", collection.rows.first.member.id
    assert_equal "Pier light", collection.rows.first.values[:caption]
    assert_equal 1, collection.rows.first.order
  end

  def test_linked_rows_reorder_the_member_and_revise_the_file
    photo = child("image-1", caption: "Pier light")
    first = child("member-1")
    second = child("member-2")
    parent = orderable_parent([first, second])
    linked = [linked_row(first, photo), linked_row(second, photo)]

    collection = RecordingStudioAttachable::AttachmentCollection.for(
      recording: parent,
      association: :images,
      fields: [:caption],
      sortable: true,
      items: linked
    )

    saved = RecordingStudioAttachable::AttachmentCollection.from_params(
      recording: parent,
      items: linked,
      params: {
        signed_editor: collection.signed_editor,
        rows: [
          { recording_id: "member-2", order: "1", caption: "Sneaky" },
          { recording_id: "member-1", order: "2", caption: "Also sneaky" }
        ]
      }
    )

    assert_equal %w[member-2 member-1], saved.reorder_ids
    assert_equal ["image-1"], saved.revisions.map { |revision| revision.recording.id }.uniq
    assert_includes saved.revisions.map(&:changes), { caption: "Sneaky" }
    assert_includes saved.revisions.map(&:changes), { caption: "Also sneaky" }
  end

  def test_signed_sheet_reloads_linked_items_on_the_default_save
    photo = linked_file("image-1", caption: "Pier light")
    first = linked_member("member-1")
    second = linked_member("member-2")
    parent = orderable_parent([first, second])
    linked = [linked_row(first, photo), linked_row(second, photo)]
    owned = child("owned-1", caption: "Owned")
    template = path_template

    collection = with_membership([owned]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: true,
        items: linked,
        return_to: "/pages/1",
        remove_label: "Remove from here",
        remove_path: template,
        orderable_message: "List every linked row."
      )
    end

    saved = with_membership([owned]) do
      with_locator(photo, first, second) do
        RecordingStudioAttachable::AttachmentCollection.from_params(
          recording: parent,
          params: {
            signed_editor: collection.signed_editor,
            rows: [
              { recording_id: "member-2", order: "1", caption: "Sneaky" },
              { recording_id: "member-1", order: "2", caption: "Also sneaky" }
            ]
          }
        )
      end
    end

    assert_equal %w[member-2 member-1], saved.reorder_ids
    assert_equal ["image-1"], saved.revisions.map { |revision| revision.recording.id }.uniq
    assert_includes saved.revisions.map(&:changes), { caption: "Sneaky" }
    assert_equal "Remove from here", saved.remove_label
    row = saved.rows.first
    assert_equal "/sheets/#{row.member.id}/files/#{row.recording.id}", saved.remove_path.call(row, {})
  end

  def test_signed_sheet_snapshots_a_remove_path_callable
    photo = linked_file("image-1", caption: "Pier light")
    member = linked_member("member-1")
    parent = orderable_parent([member])
    linked = [linked_row(member, photo)]
    collection = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: true,
        items: linked,
        return_to: "/pages/1",
        remove_path: ->(row, params) { "/pointers/#{row.member.id}?back=#{params[:return_to]}" }
      )
    end

    saved = with_membership([]) do
      with_locator(photo, member) do
        RecordingStudioAttachable::AttachmentCollection.from_params(
          recording: parent,
          params: { signed_editor: collection.signed_editor, rows: [] }
        )
      end
    end

    assert_equal "/pointers/member-1?back=/pages/1", saved.remove_path.call(saved.rows.first, {})
  end

  def test_signed_sheet_reads_the_orderable_message_back
    photo = linked_file("image-1")
    member = linked_member("member-1")
    children = [member]
    parent = orderable_parent(children)
    collection = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: true,
        items: [linked_row(member, photo)],
        orderable_message: "List every linked row."
      )
    end
    children.clear

    error = assert_raises(ArgumentError) do
      with_membership([]) do
        with_locator(photo, member) do
          RecordingStudioAttachable::AttachmentCollection.from_params(
            recording: parent,
            params: { signed_editor: collection.signed_editor, rows: [] }
          )
        end
      end
    end

    assert_equal "List every linked row.", error.message
  end

  def test_signed_sheet_rejects_a_foreign_member_a_swapped_id_and_a_foreign_file
    photo = linked_file("image-1")
    member = linked_member("member-1")
    parent = orderable_parent([member])
    collection = with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: true,
        items: [linked_row(member, photo)]
      )
    end
    foreign = linked_member("member-1", parent_id: "other-parent")
    swapped = linked_member("other-id")
    other_file = linked_file("image-1", recordable_type: "RecordingStudio::Page")

    foreign_error = assert_raises(ArgumentError) do
      reload_signed(parent, collection, photo, foreign)
    end
    swapped_error = assert_raises(ArgumentError) do
      with_membership([]) do
        GlobalID::Locator.stub(:locate, ->(gid) { gid.to_s.include?("image-1") ? photo : swapped }) do
          RecordingStudioAttachable::AttachmentCollection.from_params(
            recording: parent,
            params: { signed_editor: collection.signed_editor, rows: [] }
          )
        end
      end
    end
    file_error = assert_raises(ArgumentError) do
      reload_signed(parent, collection, other_file, member)
    end

    assert_equal RecordingStudioAttachable::AttachmentCollection::GONE, foreign_error.message
    assert_equal RecordingStudioAttachable::AttachmentCollection::GONE, swapped_error.message
    assert_equal RecordingStudioAttachable::AttachmentCollection::GONE, file_error.message
  end

  def test_explicit_empty_items_stay_empty_when_the_save_omits_them
    parent = Parent.new("parent-1")
    collection = RecordingStudioAttachable::AttachmentCollection.for(
      recording: parent,
      association: :images,
      fields: [:caption],
      sortable: false,
      items: []
    )

    saved = RecordingStudioAttachable::Queries::ForRecording.stub(:new, ->(**) { raise "membership loaded" }) do
      RecordingStudioAttachable::AttachmentCollection.from_params(
        recording: parent,
        params: { signed_editor: collection.signed_editor, rows: [] }
      )
    end

    assert_empty saved.rows
  end

  def test_placements_is_not_an_association
    error = assert_raises(ArgumentError) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: Parent.new("parent-1"),
        association: :placements,
        fields: [:caption],
        sortable: false,
        items: []
      )
    end

    assert_match(/Unknown association/, error.message)
  end

  private

  def message_for(association)
    with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: Parent.new("parent-1"),
        association: association,
        fields: [:caption],
        sortable: false
      ).empty_message
    end
  end

  def message_collection(association)
    with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: Parent.new("parent-1"),
        association: association,
        fields: [:caption],
        sortable: false
      )
    end
  end

  def linked_row(member, attachment_recording)
    Struct.new(:member, :attachment_recording).new(member, attachment_recording)
  end

  def linked_member(id, parent_id: "parent-1")
    identify(child(id), parent_id: parent_id)
  end

  def linked_file(id, recordable_type: "RecordingStudioAttachable::Attachment", **texts)
    recording = identify(child(id, **texts), parent_id: "parent-1")
    recording.define_singleton_method(:recordable_type) { recordable_type }
    recording
  end

  def identify(recording, parent_id:)
    gid = "gid://test/Recording/#{recording.id}"
    recording.define_singleton_method(:to_global_id) { gid }
    recording.define_singleton_method(:parent_recording_id) { parent_id }
    recording
  end

  def with_locator(*recordings, &)
    registry = recordings.to_h { |recording| [recording.to_global_id.to_s, recording] }
    GlobalID::Locator.stub(:locate, lambda { |gid|
      registry.fetch(gid.to_s) { raise ActiveRecord::RecordNotFound }
    }, &)
  end

  def reload_signed(parent, collection, photo, member)
    with_membership([]) do
      with_locator(photo, member) do
        RecordingStudioAttachable::AttachmentCollection.from_params(
          recording: parent,
          params: { signed_editor: collection.signed_editor, rows: [] }
        )
      end
    end
  end

  def path_template
    member_token = ["%", "{", "member_id", "}"].join
    file_token = ["%", "{", "attachment_id", "}"].join
    "/sheets/#{member_token}/files/#{file_token}"
  end

  def collection_for(parent, **options)
    with_membership([]) do
      RecordingStudioAttachable::AttachmentCollection.for(
        recording: parent,
        association: :images,
        fields: [:caption],
        sortable: false,
        **options
      )
    end
  end

  def with_membership(recordings, &)
    query = Object.new
    query.define_singleton_method(:unpaged) { recordings }
    RecordingStudioAttachable::Queries::ForRecording.stub(:new, lambda { |**kwargs|
      @query_kwargs = kwargs
      query
    }, &)
  end

  def orderable_parent(children)
    parent = Parent.new("parent-1")
    parent.define_singleton_method(:recording_studio_orderable_children) { children }
    parent.define_singleton_method(:recording_studio_orderable_reorder!) { |**| nil }
    parent
  end

  def child(id, created_at: Time.utc(2026, 1, 1), **texts)
    Child.new(
      id: id,
      created_at: created_at,
      recordable: Snapshot.new(
        name: texts.fetch(:name, id),
        description: texts[:description],
        caption: texts[:caption],
        credit: texts[:credit],
        alt_text: texts[:alt_text],
        original_filename: "#{id}.png"
      )
    )
  end
end
