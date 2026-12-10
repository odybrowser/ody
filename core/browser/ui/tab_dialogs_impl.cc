// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "ody/browser/ui/tab_dialogs_impl.h"

#include <utility>

#include "base/memory/weak_ptr.h"
#include "chrome/browser/ui/passwords/bubble_controllers/save_update_bubble_controller.h"
#include "chrome/browser/ui/passwords/passwords_model_delegate.h"
#include "components/password_manager/core/common/password_manager_ui.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_impl.h"

// static
std::unique_ptr<TabDialogs> TabDialogs::Create(tabs::TabInterface& tab,
                                               content::WebContents* contents) {
  return std::make_unique<ody::TabDialogsImpl>(tab, contents);
}

namespace ody {

// Chrome's controller for the save bubble without the bubble, as ArcCore's
// request: an answer is one of the bubble's clicks, and destroying the
// controller is the bubble closing.
class TabDialogsImpl::SaveRequest {
 public:
  SaveRequest(base::WeakPtr<PasswordsModelDelegate> delegate, bool user_action)
      : delegate_(delegate),
        state_(delegate->GetState()),
        bubble_(std::make_unique<SaveUpdateBubbleController>(
            delegate,
            user_action
                ? PasswordBubbleControllerBase::DisplayReason::kUserAction
                : PasswordBubbleControllerBase::DisplayReason::kAutomatic)) {}

  bool is_update() const {
    return state_ == password_manager::ui::PENDING_PASSWORD_UPDATE_STATE;
  }

  void Close() { bubble_.reset(); }

  void Answer(PasswordSaveResponse response) {
    std::unique_ptr<SaveUpdateBubbleController> bubble = std::move(bubble_);
    if (!bubble || !delegate_ || delegate_->GetState() != state_) {
      return;
    }
    if (response == PasswordSaveResponse::kSave) {
      bubble->OnSaveClicked();
    } else if (is_update()) {
      bubble->OnNoThanksClicked();
    } else if (response == PasswordSaveResponse::kNeverAskAgain) {
      bubble->OnNeverForThisSiteClicked();
    } else {
      bubble->OnNotNowClicked();
    }
  }

 private:
  base::WeakPtr<PasswordsModelDelegate> delegate_;
  const password_manager::ui::State state_;
  std::unique_ptr<SaveUpdateBubbleController> bubble_;
};

TabDialogsImpl::TabDialogsImpl(tabs::TabInterface& tab,
                               content::WebContents* contents)
    : TabDialogsViews(tab, contents), web_contents_(contents) {}

TabDialogsImpl::~TabDialogsImpl() = default;

void TabDialogsImpl::ShowManagePasswordsBubble(bool user_action) {
  base::WeakPtr<PasswordsModelDelegate> delegate =
      PasswordsModelDelegateFromWebContents(web_contents_);
  PageImpl* page = PageImpl::FromWebContents(web_contents_);
  if (!delegate || !page) {
    return;
  }
  const password_manager::ui::State state = delegate->GetState();
  if (state != password_manager::ui::PENDING_PASSWORD_STATE &&
      state != password_manager::ui::PENDING_PASSWORD_UPDATE_STATE) {
    return;
  }
  HideManagePasswordsBubble();
  auto request =
      std::make_shared<SaveRequest>(std::move(delegate), user_action);
  request_ = request;
  page->RequestPasswordSave(
      {.is_update = request->is_update()},
      [request](PasswordSaveResponse response) { request->Answer(response); });
}

void TabDialogsImpl::HideManagePasswordsBubble() {
  if (std::shared_ptr<SaveRequest> request = request_.lock()) {
    request->Close();
  }
}

}  // namespace ody
