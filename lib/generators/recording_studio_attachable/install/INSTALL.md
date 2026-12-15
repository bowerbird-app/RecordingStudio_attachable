Next steps:

1. Install Active Storage if the host app does not already use it.
2. Run `rails generate recording_studio_attachable:migrations`.
3. Run `rails db:migrate`.
4. Ensure host-app domain recordables declare their Recording Studio 4 hierarchy with `recording_studio_recordable(...)`.
5. Include `RecordingStudio::Capabilities::Attachable.to(...)` on each parent recordable that should accept child attachments.
6. Do not add host-specific `allowed_parent_types:` to `RecordingStudioAttachable::Attachment`; the addon declares it as a non-root child recordable and derives allowed parents from the `:attachable` capability.
7. The install generator pins the TipTap image addon with `preload: false`. Pass `import: "recording_studio_attachable/tiptap/attachment_image_addon"` on that addon. Do not import the module from `application.js`. Delete that import if it is already there. A host that copied Flatpack's TipTap pins should re-sync them to v0.2.22's `?deps=` pins.
8. To show files on a host page, call `attachable_file_list(recording)` from the view or from another component. Trashable is only needed for restore.
