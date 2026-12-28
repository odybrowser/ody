// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#ifndef ODY_BROWSER_PAGE_LIFECYCLE_H_
#define ODY_BROWSER_PAGE_LIFECYCLE_H_

#include "ody/public/page.h"

namespace content {
class WebContents;
}

namespace ody {

void ObservePageLifecycles();
Lifecycle GetPageLifecycle(content::WebContents* contents);
LifecycleAnswer GetFreezeAnswer(content::WebContents* contents);
LifecycleAnswer DiscardPage(content::WebContents* contents, bool counted);

}  // namespace ody

#endif  // ODY_BROWSER_PAGE_LIFECYCLE_H_
