import Foundation
import ODK

AppEngine.migrateDefaults()
let engine = AppEngine.make()
exit(engine.run { ApplicationDelegate.start(engine: engine) })
