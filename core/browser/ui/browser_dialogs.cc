// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/ui/dialogs/browser_dialogs.h"

#include <memory>
#include <utility>

#include "base/functional/callback_helpers.h"
#include "chrome/browser/ui/views/extensions/chooser_dialog_view.h"
#include "components/permissions/chooser_controller.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"

namespace chrome {

// As ArcCore's: Chrome's chooser dialog over the page for every caller, in
// place of the bubble Chrome hangs from its toolbar. The dialog closes with
// its page, not through the returned closure.
base::OnceClosure ShowDeviceChooserDialog(
    content::RenderFrameHost* owner,
    std::unique_ptr<permissions::ChooserController> controller) {
  extensions::ShowConstrainedDeviceChooserDialog(
      content::WebContents::FromRenderFrameHost(owner), std::move(controller));
  return base::DoNothing();
}

}  // namespace chrome
