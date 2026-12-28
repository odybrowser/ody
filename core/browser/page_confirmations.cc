#include "ody/browser/page_confirmations.h"

#include <algorithm>
#include <optional>
#include <utility>
#include <vector>

#include "base/strings/utf_string_conversions.h"
#include "components/infobars/content/content_infobar_manager.h"
#include "components/infobars/core/confirm_infobar_delegate.h"
#include "components/infobars/core/infobar.h"
#include "components/infobars/core/infobar_delegate.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_impl.h"

namespace ody {
namespace {

using Identifier = infobars::InfoBarDelegate::InfoBarIdentifier;

std::optional<Confirmation::Kind> KindOf(Identifier identifier) {
  switch (identifier) {
    case Identifier::EXTENSION_DEV_TOOLS_INFOBAR_DELEGATE:
      return Confirmation::Kind::kExtensionDebugger;
    case Identifier::INCOGNITO_CONNECTABILITY_INFOBAR_DELEGATE:
      return Confirmation::Kind::kIncognitoConnection;
    case Identifier::DEV_TOOLS_INFOBAR_DELEGATE:
      return Confirmation::Kind::kDevToolsFolder;
    default:
      return std::nullopt;
  }
}

uint64_t NextID() {
  static uint64_t next = 0;
  return ++next;
}

}  // namespace

PageConfirmations::PageConfirmations(PageImpl* page,
                                     content::WebContents* contents)
    : page_(page) {
  auto* manager = infobars::ContentInfoBarManager::FromWebContents(contents);
  if (!manager) {
    return;
  }
  observation_.Observe(manager);
  for (infobars::InfoBar* infobar : manager->infobars()) {
    OnInfoBarAdded(infobar);
  }
}

PageConfirmations::~PageConfirmations() {
  CloseAll();
}

bool PageConfirmations::Observes(content::WebContents* contents) const {
  return observation_.GetSource() ==
         infobars::ContentInfoBarManager::FromWebContents(contents);
}

void PageConfirmations::OnInfoBarAdded(infobars::InfoBar* infobar) {
  ConfirmInfoBarDelegate* delegate =
      infobar->delegate()->AsConfirmInfoBarDelegate();
  std::optional<Confirmation::Kind> kind =
      delegate ? KindOf(delegate->GetIdentifier()) : std::nullopt;
  if (!kind) {
    return;
  }
  Confirmation confirmation;
  confirmation.id = NextID();
  confirmation.kind = *kind;
  confirmation.message = base::UTF16ToUTF8(delegate->GetMessageText());
  const int buttons = delegate->GetButtons();
  if (buttons & ConfirmInfoBarDelegate::BUTTON_OK) {
    confirmation.accept_label = base::UTF16ToUTF8(
        delegate->GetButtonLabel(ConfirmInfoBarDelegate::BUTTON_OK));
  }
  if (buttons & ConfirmInfoBarDelegate::BUTTON_CANCEL) {
    confirmation.cancel_label = base::UTF16ToUTF8(
        delegate->GetButtonLabel(ConfirmInfoBarDelegate::BUTTON_CANCEL));
  }
  shown_[confirmation.id] = infobar;
  page_->RequestConfirmation(confirmation,
                             [weak = weak_factory_.GetWeakPtr(),
                              id = confirmation.id](ConfirmationAnswer answer) {
                               if (weak) {
                                 weak->Answer(id, answer);
                               }
                             });
}

void PageConfirmations::OnInfoBarRemoved(infobars::InfoBar* infobar,
                                         bool animate) {
  auto found = std::ranges::find_if(
      shown_, [infobar](const auto& entry) { return entry.second == infobar; });
  if (found == shown_.end()) {
    return;
  }
  const uint64_t id = found->first;
  shown_.erase(found);
  page_->CloseConfirmation(id);
}

void PageConfirmations::OnInfoBarReplaced(infobars::InfoBar* old_infobar,
                                          infobars::InfoBar* new_infobar) {
  OnInfoBarRemoved(old_infobar, false);
  OnInfoBarAdded(new_infobar);
}

void PageConfirmations::OnManagerWillBeDestroyed(
    infobars::InfoBarManager* manager) {
  observation_.Reset();
  CloseAll();
}

void PageConfirmations::Answer(uint64_t id, ConfirmationAnswer answer) {
  auto found = shown_.find(id);
  if (found == shown_.end()) {
    return;
  }
  infobars::InfoBar* infobar = found->second;
  shown_.erase(found);
  ConfirmInfoBarDelegate* delegate =
      infobar->delegate()->AsConfirmInfoBarDelegate();
  base::WeakPtr<PageConfirmations> weak = weak_factory_.GetWeakPtr();
  bool closes = true;
  switch (answer) {
    case ConfirmationAnswer::kAccept:
      closes = delegate->Accept();
      break;
    case ConfirmationAnswer::kCancel:
      closes = delegate->Cancel();
      break;
    case ConfirmationAnswer::kDismiss:
      delegate->InfoBarDismissed();
      break;
  }
  if (!weak) {
    return;
  }
  page_->CloseConfirmation(id);
  if (closes && observation_.IsObserving() &&
      std::ranges::contains(observation_.GetSource()->infobars(), infobar)) {
    infobar->RemoveSelf();
  }
}

void PageConfirmations::CloseAll() {
  std::vector<uint64_t> ids;
  for (const auto& [id, infobar] : shown_) {
    ids.push_back(id);
  }
  shown_.clear();
  for (uint64_t id : ids) {
    page_->CloseConfirmation(id);
  }
}

}  // namespace ody
