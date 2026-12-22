# frozen_string_literal: true

require "test_helper"
require "action_view"
require "action_controller"
require "flat_pack"
require_relative "../app/helpers/recording_studio_attachable/attachment_file_buttons_helper"
require_relative "../app/helpers/recording_studio_attachable/attachment_collections_helper"
require_relative "../app/helpers/recording_studio_attachable/application_helper"
require_relative "../app/queries/recording_studio_attachable/queries/for_recording"

class AttachmentCollectionsHelperTest < Minitest::Test
  Parent = Struct.new(:id)
  Snapshot = Struct.new(
    :name, :description, :caption, :credit, :alt_text, :original_filename,
    :content_type, :byte_size, :file,
    keyword_init: true
  )
  Child = Struct.new(:id, :created_at, :recordable, keyword_init: true)

  def test_editor_renders_one_square_med_preview_per_row_and_only_the_requested_fields
    left = child("image-1", name: "Pier", caption: "Light", credit: "Ada")
    right = child("image-2", name: "Dock", caption: "Dawn", credit: "Bea")
    html = render_editor([left, right], fields: %i[caption credit], sortable: false, return_to: "/attachment_editor")

    assert_equal 2, html.scan('src="/attachments/image-1/preview/square_med"').size +
                    html.scan('src="/attachments/image-2/preview/square_med"').size
    assert_includes html, 'src="/attachments/image-1/preview/square_med"'
    assert_includes html, 'src="/attachments/image-2/preview/square_med"'
    assert_includes html, "aspect-square"
    assert_includes html, 'class="h-full w-full object-cover"'
    refute_includes html, "max-h-72"
    assert_equal 2, html.scan("[background:var(--card-background-default)]").size
    assert_includes html, 'alt="Light"'
    assert_includes html, 'data-modal-id="attachment-image-image-1"'
    refute_match(%r{\ssrc="/attachments/image-1/file"}, html)
    refute_match(%r{\ssrc="/attachments/image-1/preview/large"}, html)
    assert_includes html, 'data-recording-studio-attachable--deferred-image-src-value="/attachments/image-1/preview/large"'
    assert_includes html, 'href="/attachments/image-1/download"'
    assert_includes html, ">Download<"
    assert_includes html, 'role="dialog"'
    refute_includes html, ">Open<"
    refute_includes html, 'href="/attachments/image-1/file"'
    assert_includes html, ">Caption<"
    assert_includes html, ">Credit<"
    assert_includes html, 'name="attachment_collection[rows][][caption]"'
    assert_includes html, 'form="attachment-collection-parent-1"'
    refute_includes html, "Alt text"
    refute_includes html, "Change"
    refute_includes html, "signed_blob"
    assert_includes html, ">Save<"
    assert_includes html, 'value="delete"'
    assert_includes html, ">Trash<"
    assert_includes html, "<svg"
    assert_includes html, 'd="m14.74 9-.346 9m-4.788 0L9.26 9m9.968-3.21'
    assert_includes html, 'data-fp-style="danger"'
    assert_includes html, 'data-fp-style="default"'
    refute_includes html, 'data-fp-style="primary"'
    assert_operator html.index('name="attachment_collection[rows][][credit]"'), :<, html.index(">Trash<")
    assert_includes html, 'type="submit"'
    assert_includes html, 'type="button"'
    assert_includes html, "redirect_mode=return_to"
    assert_includes html, "return_to=%2Fattachment_editor"
    save_at = html.index("flat-pack--unsaved-changes")
    assert_operator html.index('value="delete"'), :<, save_at
    assert_operator html.index("</form>"), :<, save_at
    refute_includes html[save_at...html.index("</form>", save_at)], "<form"
    refute_includes html, "recording-studio-attachable--collection-order"
    refute_includes html, "recording-studio-attachable--collection-display"
    refute_includes html, "slideMedia"
    refute_includes html, "flat-pack--carousel"
    refute_includes html, ">Order<"
    refute_includes html, ">Slides<"
    refute_includes html, "Previous slide"
    refute_includes html, "image-1.png"
    refute_includes html, ">PNG<"
    refute_includes html, "200 KB"
    refute_includes html, 'name="modal_id"'
    refute_includes html, 'name="modal_toast"'
    refute_includes html[/<form\b[^>]*id="attachment-collection-parent-1"[^>]*>/], 'data-turbo-frame="_top"'
  end

  def test_editor_passes_modal_id_on_the_save_form
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light", credit: "Ada")],
      fields: %i[caption credit],
      sortable: false,
      return_to: "/attachment_editor",
      modal_id: "pk-editor-xl"
    )
    list_form = form_markup(html, "attachment-collection-parent-1")

    assert_includes list_form, 'name="modal_id"'
    assert_includes list_form, 'value="pk-editor-xl"'
    refute_includes list_form, 'name="modal_toast"'
    assert_includes list_form, 'data-turbo-stream="true"'
    assert_includes list_form, 'data-turbo-frame="_top"'
  end

  def test_editor_passes_modal_toast_off_next_to_modal_id
    @displays = %i[list grid]
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light", credit: "Ada")],
      fields: %i[caption credit],
      sortable: false,
      return_to: "/attachment_editor",
      modal_id: "pk-editor",
      modal_toast: false
    )
    list_form = form_markup(html, "attachment-collection-parent-1")
    grid_form = form_markup(html, "attachment-collection-parent-1-grid-image-1")

    assert_includes list_form, 'name="modal_id"'
    assert_includes list_form, 'value="pk-editor"'
    assert_includes list_form, 'name="modal_toast"'
    assert_includes list_form, 'value="0"'
    assert_includes grid_form, 'name="modal_id"'
    assert_includes grid_form, 'value="pk-editor"'
    assert_includes grid_form, 'name="modal_toast"'
    assert_includes grid_form, 'value="0"'
  end

  def test_list_preview_wrapper_uses_auto_width
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light", credit: "Ada")],
      fields: %i[caption credit alt_text],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'class="w-auto sm:w-52 sm:max-w-52"'
    refute_includes html, "w-full sm:w-52"
    assert_includes html, "sm:flex-row"
    assert_includes html, ">Caption<"
    assert_includes html, ">Credit<"
    assert_includes html, ">Alt text<"
  end

  def test_sortable_editor_posts_order_numbers_and_omits_them_when_sorting_is_off
    image = child("image-1", name: "Pier", caption: "Light")
    parent = orderable_parent([image])
    html = render_editor([image], parent: parent, fields: [:caption], sortable: true, return_to: "/attachment_editor")

    assert_includes html, 'data-controller="recording-studio-attachable--collection-order"'
    assert_includes html, 'name="attachment_collection[rows][][order]"'
    assert_includes html, 'type="hidden"'
    assert_includes html, 'value="1"'
    assert_includes html, 'aria-label="Drag"'
    assert_includes html, "<svg"
    assert_includes html, 'd="M3.75 9h16.5m-16.5 6.75h16.5"'
    refute_includes html, ">Order<"
    refute_includes html, ">Drag<"
  end

  def test_natural_preview_keeps_proportions_and_still_opens_the_original_file
    @row_preview = :natural
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'src="/attachments/image-1/preview/med"'
    refute_includes html, "square_med"
    refute_includes html, "aspect-square"
    assert_includes html, "max-h-72"
    assert_includes html, "object-contain"
    refute_match(%r{\ssrc="/attachments/image-1/file"}, html)
    assert_includes html, 'data-recording-studio-attachable--deferred-image-src-value="/attachments/image-1/preview/large"'
    assert_includes html, 'href="/attachments/image-1/download"'
    assert_includes html, 'data-fp-modal-scroll="page"'
    refute_includes html, "max-h-[70vh]"
    refute_includes html, "fp-modal-dialog-cap"
    assert_includes html, 'role="dialog"'
  end

  def test_save_button_stays_default_until_a_field_changes
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light"), child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    save_form = html[/<form\b[^>]*flat-pack--unsaved-changes[^>]*>/]
    assert_match(/id="attachment-collection-parent-1"(?!-)/, save_form)
    save_at = html.index("flat-pack--unsaved-changes")
    inner = html[save_at...html.index("</form>", save_at)]
    save_button = inner.scan(/<button\b[^>]*>/).find { |tag| tag.include?('unsaved-changes-target="submit"') }

    assert_includes save_button, 'data-fp-style="default"'
    assert_includes save_button, 'form="attachment-collection-parent-1"'
    assert_match(/<div class="inline-flex">\s*<button[^>]*unsaved-changes-target="submit"/, inner)
    assert_includes inner, ">Save<"
    assert_includes html, 'hidden="hidden"'
    assert_includes html, 'id="attachment-collection-parent-1-trash-image-1"'
    assert_includes html, 'form="attachment-collection-parent-1-trash-image-1"'
    assert_includes html, 'id="attachment-collection-parent-1-trash-image-2"'
    refute_includes inner, "<form"
    refute_includes inner, 'data-fp-style="primary"'
  end

  def test_empty_editor_uses_the_locale_empty_message
    previous = I18n.available_locales
    I18n.available_locales = Array(previous) | %i[en fr]
    I18n.backend.store_translations(
      :fr,
      { recording_studio: { attachable: { collection: { empty_messages: { images: "Aucune image." } } } } }
    )

    html = I18n.with_locale(:fr) do
      render_editor([], fields: [:caption], sortable: false, return_to: "/attachment_editor")
    end

    assert_includes html, "Aucune image."
    refute_includes html, "No images yet."
  ensure
    I18n.available_locales = previous if previous
  end

  def test_empty_editor_has_no_save_button
    @displays = %i[list carousel]
    html = render_editor([], fields: [:caption], sortable: false, return_to: "/attachment_editor")

    assert_includes html, "No images yet."
    refute_includes html, ">Save<"
    refute_includes html, ">Slides<"
  end

  def test_both_displays_keep_one_set_of_fields_and_open_on_the_list
    left = child("image-1", name: "Pier", caption: "Light")
    right = child("image-2", name: "Dock", caption: "Dawn")
    @displays = %i[list carousel]
    @default_display = :list
    html = render_editor(
      [left, right],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_equal 2, html.scan('value="image-1"').size
    assert_equal 2, html.scan('value="image-2"').size
    assert_includes html, 'data-controller="recording-studio-attachable--collection-display"'
    assert_includes html, 'data-display="list"'
    assert_includes html, 'href="#list"'
    assert_includes html, 'href="#carousel"'
    assert_includes html, ">List<"
    assert_includes html, ">Slides<"
    assert_includes html, 'data-turbo="false"'
    assert_includes html, "collection-display#select"
    assert_includes html, 'aria-current="page"'
    assert_includes html, 'data-controller="flat-pack--carousel"'
    assert_equal 2, html.scan('data-flat-pack--carousel-target="slide"').size
    assert_equal 2, html.scan('collection-display-target="card"').size
    assert_equal 4, html.scan("[background:var(--card-background-default)]").size
    assert_includes html, 'data-recording-studio-attachable--collection-display-target="carousel" hidden'
    assert_includes html, 'aria-label="Previous slide"'
    assert_includes html, 'aria-label="Next slide"'
    refute_includes html, "Go to slide"
    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-image-2")
    assert_includes list_form, ">Save<"
    assert_includes list_form, ">Trash<"
    assert_includes list_form, 'name="attachment_collection[rows][][caption]"'
    refute_includes list_form, "slideForm"
    refute_match(/\bhidden(?:=|\s|>)/, list_form[/<form\b[^>]*>/])
    assert_includes slide_form, ">Save<"
    assert_includes slide_form, "collection-display#saveSlide"
    assert_includes slide_form, 'data-turbo="false"'
    assert_includes slide_form, "data-save-status"
    assert_includes slide_form, 'role="status"'
    refute_includes list_form, "saveSlide"
    assert_includes slide_form, 'aria-label="Trash"'
    assert_includes slide_form, 'form="attachment-collection-parent-1-slide-image-2"'
    refute_includes slide_form, ">Trash<"
    refute_includes slide_form, ">Order<"
    assert_equal 4, html.scan('name="attachment_collection[rows][][caption]"').size
    assert_equal 1, html.scan(%r{\ssrc="/attachments/image-1/preview/square_med"}).size
    refute_includes html, 'src="/attachments/image-2/preview/square_med" alt="Thumbnail 1"'
    refute_includes html, 'src="/attachments/image-1/preview/square_med" alt="Thumbnail 2"'
    assert_includes html, 'data-thumb-src="/attachments/image-1/preview/square_med"'
    refute_match(%r{\ssrc="/attachments/image-1/file"}, html)
    assert_includes html, 'data-recording-studio-attachable--deferred-image-src-value="/attachments/image-1/preview/large"'
    media_tag = html[/<div[^>]*target="slideMedia"[^>]*>/]
    assert_match(/(?<![\w-])hidden(?:=|\s|>)/, media_tag)
    preview_home = html.index('target="previewHome"')
    assert_operator preview_home, :<, html.index("/preview/square_med", preview_home)
  end

  def test_grid_tiles_keep_their_proportions_and_open_an_edit_modal
    hero = child("image-1", name: "Pier", caption: "Light")
    hero.recordable.file = sized_file("width" => "1280", "height" => 720)
    @displays = %i[list carousel grid]
    @default_display = :list
    html = render_editor(
      [hero, child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-image-1")
    grid_form = form_markup(html, "attachment-collection-parent-1-grid-image-1")
    grid = html[/data-recording-studio-attachable--collection-display-target="grid".*?<form/m]

    assert_includes html, ">Grid<"
    assert_includes html, 'href="#grid"'
    assert_includes html, "grid-cols-1"
    assert_includes html, "sm:grid-cols-2"
    assert_includes html, "lg:grid-cols-3"
    assert_includes html, "xl:grid-cols-4"
    assert_includes html, "items-start"
    assert_includes grid, "hidden"
    assert_includes grid, 'aria-label="Edit Light"'
    refute_match(%r{\ssrc="/attachments/image-1/preview/med"}, grid)
    assert_includes grid, 'data-deferred-src="/attachments/image-1/preview/med"'
    assert_includes grid, "h-auto w-full"
    refute_includes grid, "object-cover"
    refute_includes grid, "aspect-square"
    assert_includes grid, 'data-modal-id="attachment-collection-parent-1-edit-image-1"'
    assert_includes list_form, 'src="/attachments/image-1/preview/square_med"'
    assert_includes grid_form, 'id="attachment-collection-parent-1-edit-image-1"'
    refute_match(%r{\ssrc="/attachments/image-1/file"}, grid_form)
    refute_match(%r{\ssrc="/attachments/image-1/preview/large"}, grid_form)
    assert_includes grid_form, 'data-recording-studio-attachable--deferred-image-src-value="/attachments/image-1/preview/large"'
    assert_includes grid_form, 'href="/attachments/image-1/download"'
    assert_includes grid_form, 'data-fp-modal-scroll="page"'
    refute_includes grid_form, "fp-modal-dialog-cap"
    refute_includes grid_form, "max-h-[70vh]"
    assert_includes grid_form, "h-auto w-full"
    refute_includes grid_form, "image-1.png"
    assert_includes grid_form, ">PNG<"
    assert_includes grid_form, "1280 × 720"
    assert_includes html, 'width="1280"'
    assert_includes html, 'height="720"'
    assert_includes grid_form, "200 KB"
    refute_includes grid_form, "px-14"
    assert_includes grid_form, "collection-display#saveSlide"
    assert_includes grid_form, 'data-turbo="false"'
    assert_includes grid_form, "data-save-status"
    assert_includes grid_form, 'role="status"'
    assert_includes grid_form, 'aria-label="Trash"'
    refute_includes grid_form, ">Order<"
    refute_includes grid_form, 'name="attachment_collection[rows][][order]"'
    refute_includes list_form, "gridForm"
    refute_includes list_form, "saveSlide"
    assert_includes slide_form, "px-14"
    assert_equal 6, html.scan('name="attachment_collection[rows][][caption]"').size
    refute_match(/\bhidden(?:=|\s|>)/, list_form[/<form\b[^>]*>/])
  end

  def test_grid_alone_has_no_switch_and_opens_on_the_tiles
    @displays = [:grid]
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'data-display="grid"'
    assert_includes html, 'src="/attachments/image-1/preview/med"'
    refute_includes html, 'target="grid" hidden'
    refute_includes html, ">List<"
    refute_includes html, ">Slides<"
    refute_includes html, 'href="#list"'
    refute_includes html, "flat-pack--carousel"
    refute_includes html, 'id="attachment-collection-parent-1"'
    assert_includes html, 'id="attachment-collection-parent-1-grid-image-1"'
  end

  def test_slide_cards_show_file_facts_above_the_fields_and_the_list_does_not
    @displays = %i[list carousel]
    hero = child("image-1", name: "Pier", caption: "Light")
    hero.recordable.file = sized_file("width" => "1280", "height" => 720)
    html = render_editor(
      [hero, child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-image-1")
    caption = slide_form.index('name="attachment_collection[rows][][caption]"')

    refute_includes slide_form, "image-1.png"
    assert_includes slide_form, ">PNG<"
    assert_includes slide_form, "1280 × 720"
    assert_includes slide_form, "200 KB"
    assert_includes slide_form, "px-[var(--badge-padding-x-sm)]"
    assert_includes slide_form, "px-14"
    assert_operator slide_form.index(">PNG<"), :<, caption
    assert_operator slide_form.index("1280 × 720"), :<, caption
    assert_operator slide_form.index("200 KB"), :<, caption
    refute_includes list_form, "image-1.png"
    refute_includes list_form, ">PNG<"
    refute_includes list_form, "1280 × 720"
    refute_includes list_form, "200 KB"
  end

  def test_slides_open_on_the_first_image_with_the_other_rows_still_in_the_form
    @displays = [:carousel]
    @default_display = :carousel
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light"), child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    refute_includes html, "<li"
    assert_equal 2, html.scan('data-flat-pack--carousel-target="slide"').size
    assert_equal 2, html.scan('collection-display-target="card"').size
    assert_includes html, 'data-display="carousel"'
    assert_includes html, 'data-controller="flat-pack--carousel"'
    viewport = html[/class="[^"]*flat-pack-carousel__viewport[^"]*"/]
    assert_includes viewport, "border-0"
    assert_includes viewport, "bg-transparent"
    refute_includes viewport, "carousel-viewport-border-color"
    refute_includes viewport, "carousel-viewport-background-color"
    refute_includes html, "--carousel-viewport-background-color"
    assert_operator html.index("flat-pack-carousel__viewport"), :<, html.index('data-flat-pack--carousel-target="thumb"')
    assert_equal 2, html.scan('data-flat-pack--carousel-target="thumb"').size
    assert_includes html, 'src="/attachments/image-2/preview/square_med" alt="Thumbnail 1"'
    assert_includes html, 'src="/attachments/image-1/preview/square_med" alt="Thumbnail 2"'
    assert_operator html.index("flat-pack--carousel"), :<, html.index('value="image-1"')
    assert_equal 2, html.scan("[background:var(--card-background-default)]").size
    assert_includes html, "aspect-square w-full overflow-hidden rounded-lg"
    assert_includes html, "aspect-ratio: 1/1"
    assert_includes html, 'data-flat-pack--carousel-side-preview-value="false"'
    assert_includes html, 'data-flat-pack--carousel-items-per-view-mobile-value="1"'
    assert_includes html, 'data-flat-pack--carousel-items-per-view-tablet-value="1"'
    assert_includes html, 'data-flat-pack--carousel-items-per-view-desktop-value="1"'
    assert_includes html, 'aria-label="Previous slide"'
    refute_includes html, "Go to slide"
    assert_includes html, 'data-lightbox-src="/attachments/image-1/file"'
    refute_match(%r{\ssrc="/attachments/image-1/file"}, html)
    assert_includes html, 'data-recording-studio-attachable--deferred-image-src-value="/attachments/image-1/preview/large"'
    refute_includes html, 'target="carousel" hidden'
    refute_includes html, ">List<"
    refute_includes html, 'href="#list"'
    assert_equal 2, html.scan('name="attachment_collection[rows][][caption]"').size
    assert_includes html, "group-data-[display=carousel]:min-h-[26rem]"
    assert_includes html, "group-data-[display=carousel]:rounded-none"
    assert_equal 2, html.scan(">Save<").size
    assert_equal 2, html.scan('aria-label="Trash"').size
    refute_includes html, ">Trash<"
    refute_includes html, 'id="attachment-collection-parent-1"'
    assert_includes html, 'id="attachment-collection-parent-1-slide-image-1"'
    refute_includes html, ">Order<"
    media_tag = html[/<div[^>]*target="slideMedia"[^>]*>/]
    refute_match(/(?<![\w-])hidden(?:=|\s|>)/, media_tag)
    slide_media = html.index('target="slideMedia"')
    preview_in_card = html.index("/preview/square_med", slide_media)
    assert_operator slide_media, :<, preview_in_card
    refute_includes html, 'target="previewHome"'
    assert_equal 1, html.scan('data-modal-id="attachment-image-image-1"').size
  end

  def test_one_slide_hides_the_pager
    @displays = [:carousel]
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'data-display="carousel"'
    assert_includes html, 'data-controller="flat-pack--carousel"'
    assert_equal 1, html.scan('data-flat-pack--carousel-target="thumb"').size
    assert_includes html, 'src="/attachments/image-1/preview/square_med" alt="Thumbnail 1"'
    refute_includes html, "Previous slide"
    refute_includes html, "Next slide"
    refute_includes html, "Go to slide"
  end

  def test_items_per_view_sets_how_many_cards_the_carousel_shows
    @displays = [:carousel]
    @items_per_view = { mobile: 1, tablet: 2, desktop: 3 }
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light"), child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'data-flat-pack--carousel-items-per-view-mobile-value="1"'
    assert_includes html, 'data-flat-pack--carousel-items-per-view-tablet-value="2"'
    assert_includes html, 'data-flat-pack--carousel-items-per-view-desktop-value="3"'
  end

  def test_side_preview_peeks_the_next_slide
    @displays = [:carousel]
    @side_preview = true
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light"), child("image-2", name: "Dock", caption: "Dawn")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, 'data-flat-pack--carousel-side-preview-value="true"'
    assert_equal 2, html.scan('name="attachment_collection[rows][][caption]"').size
  end

  def test_natural_slides_use_a_wider_frame
    @displays = [:carousel]
    @row_preview = :natural
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    assert_includes html, "aspect-ratio: 4/3"
    refute_includes html, "aspect-ratio: 1/1"
    assert_includes html, 'src="/attachments/image-1/preview/med" alt="Thumbnail 1"'
  end

  def test_linked_rows_reuse_list_slides_and_grid_and_open_the_file
    photo = child("image-1", name: "Pier", caption: "Light", credit: "Ada")
    member = Child.new(id: "member-1", created_at: Time.utc(2026, 1, 1), recordable: photo.recordable)
    linked = Struct.new(:member, :attachment_recording).new(member, photo)
    parent = orderable_parent([member])
    @displays = %i[list carousel grid]
    html = render_editor(
      [photo],
      parent: parent,
      fields: %i[caption credit alt_text],
      sortable: true,
      return_to: "/pages/1",
      association: :images,
      items: [linked],
      remove_label: "Remove from here",
      remove_path: ->(row, _params) { "/pointers/#{row.member.id}" }
    )

    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-member-1")
    grid = html[/data-recording-studio-attachable--collection-display-target="grid".*?<form/m]

    assert_includes html, ">List<"
    assert_includes html, ">Slides<"
    assert_includes html, ">Grid<"
    assert_includes html, ">Caption<"
    assert_includes html, "Light"
    assert_includes html, ">Credit<"
    assert_includes html, "Ada"
    assert_includes html, 'name="attachment_collection[rows][][caption]"'
    assert_includes html, 'name="attachment_collection[rows][][credit]"'
    assert_includes html, 'name="attachment_collection[rows][][alt_text]"'
    assert_includes html, "flat-pack-input"
    assert_includes html, "border-[var(--surface-border-color)]"
    assert_includes html, ">Remove from here<"
    assert_includes html, 'form="attachment-collection-parent-1-trash-member-1"'
    assert_includes html, 'value="member-1"'
    assert_includes html, 'action="/pointers/member-1'
    assert_includes html, 'name="attachment_collection[rows][][order]"'
    assert_includes html, 'aria-label="Drag"'
    assert_includes html, "<svg"
    assert_includes html, 'd="M3.75 9h16.5m-16.5 6.75h16.5"'
    assert_includes html, 'aria-label="Edit Light"'
    assert_includes html, 'data-modal-id="attachment-collection-parent-1-edit-member-1"'
    assert_includes html, "grid-cols-1"
    assert_includes html, "sm:grid-cols-2"
    assert_includes html, "lg:grid-cols-3"
    assert_includes html, "xl:grid-cols-4"
    assert_includes grid, 'aria-label="Edit Light"'
    refute_match(%r{\ssrc="/attachments/image-1/preview/med"}, grid)
    assert_includes grid, 'data-deferred-src="/attachments/image-1/preview/med"'
    assert_includes list_form, ">Save<"
    assert_includes slide_form, ">Save<"
    refute_includes html, ">Trash<"
    refute_includes html, ">Order<"
    refute_includes html, ">Drag<"
    refute_includes html, ">Edit<"
  end

  def test_list_and_slides_keep_flatpack_field_borders_on_direct_images
    @displays = %i[list carousel]
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light", credit: "Ada")],
      fields: %i[caption credit alt_text],
      sortable: false,
      return_to: "/attachment_editor"
    )

    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-image-1")

    assert_includes list_form, "flat-pack-input"
    assert_includes list_form, "border-[var(--surface-border-color)]"
    assert_includes list_form, 'name="attachment_collection[rows][][caption]"'
    assert_includes list_form, 'name="attachment_collection[rows][][credit]"'
    assert_includes list_form, 'name="attachment_collection[rows][][alt_text]"'
    assert_includes slide_form, "flat-pack-input"
    assert_includes slide_form, "border-[var(--surface-border-color)]"
    assert_includes slide_form, 'name="attachment_collection[rows][][caption]"'
    refute_includes html, ">Order<"
    refute_includes html, ">Drag<"
  end

  def test_grid_tiles_are_direct_buttons_with_previews
    @displays = [:grid]
    html = render_editor(
      [child("image-1", name: "Pier", caption: "Light")],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    grid = html[/data-recording-studio-attachable--collection-display-target="grid".*?<form/m]

    assert_includes grid, "<button"
    assert_includes grid, 'aria-label="Edit Light"'
    assert_includes grid, 'data-modal-id="attachment-collection-parent-1-edit-image-1"'
    assert_includes grid, 'src="/attachments/image-1/preview/med"'
    refute_includes grid, 'data-deferred-src="/attachments/image-1/preview/med"'
    assert_includes grid, "grid-cols-1"
    refute_includes grid, "flex w-full flex-col gap-3"
    refute_includes grid, ">Remove from here<"
  end

  def test_sortable_slides_keep_order_inputs_and_hide_the_reorder_controls
    image = child("image-1", name: "Pier", caption: "Light")
    parent = orderable_parent([image])
    @displays = %i[list carousel]
    @default_display = :carousel
    html = render_editor(
      [image],
      parent: parent,
      fields: [:caption],
      sortable: true,
      return_to: "/attachment_editor"
    )

    list_form = form_markup(html, "attachment-collection-parent-1")
    slide_form = form_markup(html, "attachment-collection-parent-1-slide-image-1")

    assert_includes list_form, 'name="attachment_collection[rows][][order]"'
    assert_includes list_form, 'value="1"'
    assert_includes list_form, 'aria-label="Drag"'
    assert_includes list_form, "<svg"
    assert_includes list_form, 'd="M3.75 9h16.5m-16.5 6.75h16.5"'
    refute_includes list_form, ">Order<"
    refute_includes list_form, ">Drag<"
    assert_match(/\bhidden(?:=|\s|>)/, list_form[/<form\b[^>]*>/])
    refute_includes slide_form, 'name="attachment_collection[rows][][order]"'
    refute_includes slide_form, ">Order<"
    refute_includes slide_form, ">Drag<"
    refute_includes slide_form, 'aria-label="Drag"'
  end

  def test_image_titles_skip_a_raw_filename_and_other_files_keep_theirs
    hash = "fe1d0da3b61d39e2a8e4d11bd37c5e79"
    photo = child(hash, name: hash, caption: nil)
    photo.recordable.content_type = "image/jpeg"
    photo.recordable.original_filename = "#{hash}.jpg"
    photo.recordable.byte_size = 204_800
    photo.recordable.file = sized_file("width" => 640, "height" => 480)

    named = child("image-2", name: "Pier", caption: nil)
    named.recordable.original_filename = "fe1d0da3b61d39e2a8e4d11bd37c5e79.jpg"

    captioned = child("image-3", name: hash, caption: "Morning light")
    captioned.recordable.original_filename = "#{hash}.jpg"

    notes = child("notes", name: "notes", caption: nil)
    notes.recordable.content_type = "application/pdf"
    notes.recordable.original_filename = "field-notes.pdf"
    notes.recordable.byte_size = 4096

    @displays = %i[carousel grid]
    html = render_editor(
      [photo, named, captioned, notes],
      fields: [:caption],
      sortable: false,
      return_to: "/attachment_editor"
    )

    photo_slide = form_markup(html, "attachment-collection-parent-1-slide-#{hash}")
    named_slide = form_markup(html, "attachment-collection-parent-1-slide-image-2")
    captioned_slide = form_markup(html, "attachment-collection-parent-1-slide-image-3")
    notes_slide = form_markup(html, "attachment-collection-parent-1-slide-notes")
    photo_grid = form_markup(html, "attachment-collection-parent-1-grid-#{hash}")
    notes_grid = form_markup(html, "attachment-collection-parent-1-grid-notes")
    grid = html[/data-recording-studio-attachable--collection-display-target="grid".*/m]

    refute_includes photo_slide, "#{hash}.jpg"
    assert_includes photo_slide, ">JPEG<"
    assert_includes photo_slide, "640 × 480"
    assert_includes photo_slide, "200 KB"
    assert_includes photo_slide, ">Image</h2>"
    assert_includes photo_slide, 'aria-label="View Image"'
    assert_includes photo_slide, 'alt="Image"'
    refute_includes named_slide, "fe1d0da3b61d39e2a8e4d11bd37c5e79.jpg"
    assert_includes named_slide, ">Pier</h2>"
    assert_includes named_slide, 'aria-label="View Pier"'
    assert_includes captioned_slide, ">Morning light</h2>"
    assert_includes captioned_slide, 'aria-label="View Morning light"'
    refute_includes captioned_slide, "#{hash}.jpg"
    assert_includes notes_slide, "field-notes.pdf"
    assert_includes notes_slide, ">PDF<"
    assert_includes notes_slide, ">notes</h2>"
    assert_includes notes_slide, 'aria-label="View notes"'
    refute_includes photo_grid, "#{hash}.jpg"
    assert_includes photo_grid, ">JPEG<"
    assert_includes photo_grid, ">Image</h2>"
    assert_includes grid, 'aria-label="Edit Image"'
    assert_includes notes_grid, "field-notes.pdf"
    assert_includes notes_grid, ">notes</h2>"
    assert_includes grid, 'aria-label="Edit notes"'
  end

  private

  def form_markup(html, id)
    html[%r{<form\b[^>]*\bid="#{Regexp.escape(id)}"[^>]*>.*?</form>}m]
  end

  def render_editor(recordings, **options)
    query = Object.new
    query.define_singleton_method(:unpaged) { recordings }
    RecordingStudioAttachable::Queries::ForRecording.stub(:new, ->(**) { query }) do
      editor_view.attachment_collection_editor(
        options.fetch(:parent, Parent.new("parent-1")),
        association: options.fetch(:association, :images),
        fields: options.fetch(:fields),
        sortable: options.fetch(:sortable),
        preview: @row_preview || :square,
        displays: @displays || [:list],
        default_display: @default_display,
        side_preview: @side_preview || false,
        items_per_view: @items_per_view || 1,
        items: options[:items],
        remove_label: options[:remove_label],
        remove_path: options[:remove_path],
        url: "/save",
        return_to: options.fetch(:return_to),
        modal_id: options[:modal_id],
        **(options.key?(:modal_toast) ? { modal_toast: options[:modal_toast] } : {})
      )
    end
  end

  def editor_view
    return @editor_view if defined?(@editor_view)

    load_flat_pack_components!
    paths = [RecordingStudioAttachable::Engine.root.join("app/views")]
    controller = ActionController::Base.new
    controller.request = ActionDispatch::TestRequest.create
    controller.response = ActionDispatch::TestResponse.new
    view = ActionView::Base.with_empty_template_cache.with_view_paths(paths, {}, controller)
    view.extend(RecordingStudioAttachable::ApplicationHelper)
    view.define_singleton_method(:authorized_attachment_preview_path) do |recording, variant|
      "/attachments/#{recording.id}/preview/#{variant}"
    end
    view.define_singleton_method(:authorized_attachment_file_path) do |recording|
      "/attachments/#{recording.id}/file"
    end
    view.define_singleton_method(:attachable_download_attachment_path) do |recording|
      "/attachments/#{recording.id}/download"
    end
    view.define_singleton_method(:attachable_destroy_attachment_path) do |recording, **options|
      query = options.map { |key, value| "#{key}=#{CGI.escape(value.to_s)}" }.join("&")
      "/attachments/#{recording.id}?#{query}"
    end
    view.define_singleton_method(:attachable_attachment_path) do |recording, **options|
      query = options.map { |key, value| "#{key}=#{CGI.escape(value.to_s)}" }.join("&")
      "/attachments/#{recording.id}?#{query}"
    end
    @editor_view = view
  end

  def load_flat_pack_components!
    root = Gem.loaded_specs.fetch("flat_pack").full_gem_path
    locale = File.join(root, "config/locales/flatpack.en.yml")
    unless I18n.load_path.include?(locale)
      I18n.load_path << locale
      I18n.backend.load_translations
    end
    %w[
      lib/flat_pack/button/style_registry.rb
      app/components/flat_pack/base_component.rb
      app/components/flat_pack/shared/icon_component.rb
      app/components/flat_pack/button/pill_style.rb
      app/components/flat_pack/button/icon_options.rb
      app/components/flat_pack/button/component.rb
      app/components/flat_pack/shared/pad_text_sizes.rb
      app/components/flat_pack/shared/slide_indicator.rb
      app/components/flat_pack/button/pill/component.rb
      app/components/flat_pack/form_field/control_styles.rb
      app/components/flat_pack/form_field/component.rb
      app/components/flat_pack/clipboard/state_icons.rb
      app/components/flat_pack/clipboard/quick_copy.rb
      app/components/flat_pack/text_input/component.rb
      app/components/flat_pack/tooltip/component.rb
      app/components/flat_pack/badge/component.rb
      app/components/flat_pack/grid/component.rb
      app/components/flat_pack/pane_scroll.rb
      app/components/flat_pack/modal/component.rb
      app/components/flat_pack/carousel/component.rb
      app/components/flat_pack/card/background.rb
      app/components/flat_pack/card/media/component.rb
      app/components/flat_pack/card/header/component.rb
      app/components/flat_pack/card/body/component.rb
      app/components/flat_pack/card/footer/component.rb
      app/components/flat_pack/card/component.rb
    ].each { |path| FlatPackComponentLoad.require_component(root, path) }
  end

  def orderable_parent(children)
    parent = Parent.new("parent-1")
    parent.define_singleton_method(:recording_studio_orderable_children) { children }
    parent.define_singleton_method(:recording_studio_orderable_reorder!) { |**| nil }
    parent
  end

  def child(id, name:, caption: nil, credit: nil)
    Child.new(
      id: id,
      created_at: Time.utc(2026, 1, 1),
      recordable: Snapshot.new(
        name: name,
        description: nil,
        caption: caption,
        credit: credit,
        alt_text: "Hidden alt",
        original_filename: "#{id}.png",
        content_type: "image/png",
        byte_size: 204_800
      )
    )
  end

  def sized_file(metadata)
    blob = Object.new
    blob.define_singleton_method(:metadata) { metadata }
    file = Object.new
    file.define_singleton_method(:attached?) { true }
    file.define_singleton_method(:blob) { blob }
    file
  end
end
