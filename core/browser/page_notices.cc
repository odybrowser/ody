#include <utility>

#include "components/blocked_content/popup_blocker_tab_helper.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_confirmations.h"
#include "ody/browser/page_impl.h"
#include "third_party/blink/public/common/input/web_input_event.h"
#include "ui/base/mojom/window_open_disposition.mojom.h"

namespace ody {

void PageImpl::ObserveNotices(content::WebContents* contents) {
  auto* helper =
      blocked_content::PopupBlockerTabHelper::FromWebContents(contents);
  blocked_content::UrlListManager* manager =
      helper ? helper->manager() : nullptr;
  if (popup_observation_.GetSource() != manager) {
    popup_observation_.Reset();
    if (manager) {
      popup_observation_.Observe(manager);
    }
  }
  if (!confirmations_ || !confirmations_->Observes(contents)) {
    confirmations_ = std::make_unique<PageConfirmations>(this, contents);
  }
}

void PageImpl::StopObservingNotices() {
  confirmations_.reset();
  popup_observation_.Reset();
}

std::vector<BlockedPopup> PageImpl::GetBlockedPopups() const {
  std::vector<BlockedPopup> popups;
  auto* helper = web_contents()
                     ? blocked_content::PopupBlockerTabHelper::FromWebContents(
                           web_contents())
                     : nullptr;
  if (helper) {
    for (const auto& [id, url] : helper->GetBlockedPopupRequests()) {
      popups.push_back({id, url.spec()});
    }
  }
  return popups;
}

void PageImpl::OpenBlockedPopup(int32_t id) {
  auto* helper = web_contents() && !closing_
                     ? blocked_content::PopupBlockerTabHelper::FromWebContents(
                           web_contents())
                     : nullptr;
  if (!helper) {
    return;
  }
  base::WeakPtr<PageImpl> weak = weak_factory_.GetWeakPtr();
  helper->ShowBlockedPopup(id, ui::mojom::WindowOpenDisposition::kCurrentTab);
  if (weak) {
    NotifyStateChanged();
  }
}

void PageImpl::BlockedUrlAdded(int32_t id, const GURL& url) {
  NotifyStateChanged();
}

void PageImpl::OnUrlListManagerDestroying(
    blocked_content::UrlListManager* manager) {
  popup_observation_.Reset();
}

void PageImpl::RequestConfirmation(const Confirmation& confirmation,
                                   ConfirmationReply reply) {
  if (observer_) {
    observer_->OnPageConfirmation(confirmation, std::move(reply));
  }
}

void PageImpl::CloseConfirmation(uint64_t id) {
  if (observer_) {
    observer_->OnPageConfirmationClosed(id);
  }
}

void PageImpl::OnInteracted() {
  if (observer_) {
    observer_->OnPageInteracted();
  }
}

void PageImpl::OnPaste() {
  OnInteracted();
}

void PageImpl::DidGetUserInteraction(const blink::WebInputEvent& event) {
  if (event.GetType() == blink::WebInputEvent::Type::kMouseDown) {
    OnInteracted();
  }
}

void PageImpl::FrameReceivedUserActivation(
    content::RenderFrameHost* render_frame_host) {
  if (web_contents() &&
      render_frame_host == web_contents()->GetPrimaryMainFrame()) {
    OnInteracted();
  }
}

}
