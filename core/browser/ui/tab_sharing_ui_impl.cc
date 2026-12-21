// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include <utility>

#include "chrome/browser/ui/tab_sharing/tab_sharing_ui.h"
#include "ody/browser/page_impl.h"

void SetTabSharingUI(content::WebContents* contents,
                     base::WeakPtr<TabSharingUI> ui) {
  if (ody::PageImpl* page = ody::PageImpl::FromWebContents(contents)) {
    page->SetTabSharingUI(std::move(ui));
  }
}

void ClearTabSharingUI(content::WebContents* contents) {
  if (ody::PageImpl* page = ody::PageImpl::FromWebContents(contents)) {
    page->SetTabSharingUI(nullptr);
  }
}
