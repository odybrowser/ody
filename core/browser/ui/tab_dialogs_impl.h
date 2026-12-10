// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#ifndef ODY_BROWSER_UI_TAB_DIALOGS_IMPL_H_
#define ODY_BROWSER_UI_TAB_DIALOGS_IMPL_H_

#include <memory>

#include "base/memory/raw_ptr.h"
#include "chrome/browser/ui/views/tab_dialogs_views.h"

namespace ody {

// Chrome's tab dialogs with the password bubble taken out, as ArcCore's own
// TabDialogs: a pending save or update goes to the page's observer as a
// request, and the bubble's other states are dropped. Chrome's bubble needs a
// toolbar to hang from.
class TabDialogsImpl : public TabDialogsViews {
 public:
  TabDialogsImpl(tabs::TabInterface& tab, content::WebContents* contents);
  TabDialogsImpl(const TabDialogsImpl&) = delete;
  TabDialogsImpl& operator=(const TabDialogsImpl&) = delete;
  ~TabDialogsImpl() override;

  // TabDialogs:
  void ShowManagePasswordsBubble(bool user_action) override;
  void HideManagePasswordsBubble() override;

 private:
  class SaveRequest;

  raw_ptr<content::WebContents> web_contents_;
  // The observer's. A hide leaves it stale and tells nobody, as ArcCore's.
  std::weak_ptr<SaveRequest> request_;
};

}  // namespace ody

#endif  // ODY_BROWSER_UI_TAB_DIALOGS_IMPL_H_
