// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#ifndef ODY_BROWSER_UI_PERMISSION_PROMPT_IMPL_H_
#define ODY_BROWSER_UI_PERMISSION_PROMPT_IMPL_H_

#include <memory>
#include <optional>
#include <vector>

#include "base/memory/weak_ptr.h"
#include "components/permissions/permission_prompt.h"
#include "ody/public/page.h"

namespace content {
class WebContents;
}

namespace ody {

class PageImpl;

class PermissionPromptImpl : public permissions::PermissionPrompt {
 public:
  PermissionPromptImpl(content::WebContents* web_contents, Delegate* delegate);
  PermissionPromptImpl(const PermissionPromptImpl&) = delete;
  PermissionPromptImpl& operator=(const PermissionPromptImpl&) = delete;
  ~PermissionPromptImpl() override;

  bool UpdateAnchor() override;
  TabSwitchingBehavior GetTabSwitchingBehavior() override;
  permissions::PermissionPromptDisposition GetPromptDisposition()
      const override;
  bool IsAskPrompt() const override;
  std::optional<gfx::Rect> GetViewBoundsInScreen() const override;
  std::vector<permissions::ElementAnchoredBubbleVariant> GetPromptVariants()
      const override;
  std::optional<permissions::feature_params::PermissionElementPromptPosition>
  GetPromptPosition() const override;

 private:
  void Show();
  void Reply(PermissionResponse response);

  base::WeakPtr<PageImpl> page_;
  base::WeakPtr<Delegate> delegate_;
  PermissionRequest request_;
  bool shown_ = false;
  base::WeakPtrFactory<PermissionPromptImpl> weak_factory_{this};
};

}  // namespace ody

#endif  // ODY_BROWSER_UI_PERMISSION_PROMPT_IMPL_H_
