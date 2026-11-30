Rails.application.routes.draw do
  # Signed blob redirect, representation redirect, and Disk show and update.
  # The anonymous direct_uploads route stays undrawn.
  RecordingStudioAttachable::ActiveStorageRoutes.draw(self)

  devise_for :users

  get "/recording_studio", to: redirect("/"), as: nil
  mount RecordingStudio::Engine, at: "/recording_studio"
  mount RecordingStudioOauth::Engine, at: "/recording_studio_oauth"
  mount RecordingStudioAttachable::Engine, at: "/recording_studio_attachable"
  mount RecordingStudioApi::Engine, at: "/recording_studio_api"
  mount RecordingStudioMcp::Engine, at: "/recording_studio_mcp" if defined?(RecordingStudioMcp::Engine)
  mount RecordingStudioSiteSettings::Engine, at: "/recording_studio_site_settings"
  recording_studio_admin_for :admin, at: "/admin", root_section: :attachments

  RecordingStudioOauth::ProtectedResourceRegistry.draw_origin_well_known(self)
  get "APIdocs/:version/openapi.json",
      to: "recording_studio_api/scalar_docs#openapi",
      defaults: { api_key: "public", engine_mount_path: "/recording_studio_api" },
      as: :api_docs_openapi

  get "setup", to: "docs#setup", as: :setup_docs
  get "config", to: "docs#configuration", as: :configuration_docs
  get "methods", to: "docs#methods_reference", as: :methods_docs
  get "plugins", to: "docs#plugins", as: :plugins_docs
  get "picker", to: "docs#picker", as: :picker_docs
  get "resizing", to: "docs#resizing", as: :resizing_docs
  get "url_modes", to: "docs#url_modes", as: :url_modes_docs
  get "gem_views", to: "docs#gem_views", as: :gem_views_docs
  get "recordables", to: "docs#recordables", as: :recordables_docs
  get "query", to: "docs#query", as: :query_docs
  get "recording_tree", to: "recording_trees#index", as: :recording_tree
  get "chat/demo", to: "chat_demo#show", as: :chat_demo
  post "chat/demo/messages", to: "chat_demo#create", as: :chat_demo_messages
    post "chat/demo/messages/:id/attachments", to: "chat_demo#attach_attachment", as: :chat_demo_message_attachments
    delete "chat/demo/messages/:id/attachments/:attachment_recording_id",
      to: "chat_demo#detach_attachment",
      as: :chat_demo_message_attachment
  delete "chat/demo", to: "chat_demo#destroy", as: :reset_chat_demo
  get "fake_oauth/authorize",
      to: "fake_oauth#authorize",
      constraints: ->(req) { req.params[:client_id].to_s == FakeOauth::CLIENT_ID }
  post "fake_oauth/token",
       to: "fake_oauth#token",
       constraints: ->(req) { req.params[:client_id].to_s == FakeOauth::CLIENT_ID }
  post "fake_oauth/revoke",
       to: "fake_oauth#revoke",
       constraints: ->(req) { req.params[:client_id].to_s == FakeOauth::CLIENT_ID }
  get "fake_oauth/authorize", to: "fake_dropbox_oauth#authorize"
  post "fake_oauth/token", to: "fake_dropbox_oauth#token"
  post "fake_oauth/revoke", to: "fake_dropbox_oauth#revoke"

  get "upload_providers/demo", to: "upload_providers#show", as: :demo_upload_provider
  post "upload_providers/demo", to: "upload_providers#create"
  resources :pages, only: %i[show edit update]
  get "attachment_chromes", to: "attachment_chromes#show", as: :attachment_chromes
  get "attachment_editor", to: "attachment_editors#show", as: :attachment_editor

  root "home#index"
end
