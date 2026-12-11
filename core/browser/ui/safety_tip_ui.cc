// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/lookalikes/safety_tip_ui.h"

#include <utility>

#include "base/functional/callback.h"

// As ArcCore's: no safety tip, and the caller hears that the user did nothing.
void ShowSafetyTipDialog(
    content::WebContents* web_contents,
    security_state::SafetyTipStatus type,
    const GURL& suggested_url,
    base::OnceCallback<void(SafetyTipInteraction)> close_callback) {
  if (close_callback) {
    std::move(close_callback).Run(SafetyTipInteraction::kNoAction);
  }
}
