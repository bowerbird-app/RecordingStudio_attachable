// Import and register all your controllers from the importmap via controllers/**/*_controller
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
import "recording_studio_attachable/byte_chart"
eagerLoadControllersFrom("controllers", application)

// Eager load FlatPack controllers
eagerLoadControllersFrom("controllers/flat_pack", application)
eagerLoadControllersFrom("controllers/recording_studio_attachable", application)
eagerLoadControllersFrom("controllers/recording_studio_admin", application)
