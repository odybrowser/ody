// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "ody/browser/ui/autofill_bubble_handler_impl.h"

#include <utility>

#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "chrome/browser/ui/autofill/autofill_bubble_base.h"
#include "chrome/browser/ui/autofill/payments/save_card_bubble_controller_impl.h"
#include "chrome/browser/ui/autofill/payments/save_card_ui.h"
#include "chrome/browser/ui/autofill/save_address_bubble_controller.h"
#include "chrome/browser/ui/autofill/update_address_bubble_controller.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "components/autofill/core/browser/ui/payments/payments_ui_closed_reasons.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_impl.h"

namespace ody {

namespace {

// What every bubble comes back as, as ArcCore's: Chrome's controllers need one
// to go on, and nothing of it is ever on screen.
autofill::AutofillBubbleBase* NoBubble() {
  class Bubble : public autofill::AutofillBubbleBase {
   public:
    void Hide() override {}
    bool IsMouseHovered() const override { return false; }
  };
  static base::NoDestructor<Bubble> bubble;
  return bubble.get();
}

PageImpl* PageShowing(content::WebContents* web_contents) {
  return PageImpl::FromWebContents(web_contents->GetOutermostWebContents());
}

// The card bubble's Save or its No thanks, then the bubble closing, as
// ArcCore's request answers.
void AnswerCardSave(content::WebContents* web_contents, bool save) {
  auto* controller =
      web_contents ? autofill::SaveCardBubbleControllerImpl::FromWebContents(
                         web_contents)
                   : nullptr;
  if (!controller) {
    return;
  }
  if (!save) {
    controller->OnBubbleClosed(autofill::PaymentsUiClosedReason::kCancelled);
    return;
  }
  // Ody's own: ArcCore saves whatever the state, and Chrome's Save is fatal
  // once another answer has ended the offer.
  switch (controller->GetPaymentsBubbleType()) {
    case autofill::PaymentsBubbleType::kInactive:
    case autofill::PaymentsBubbleType::kUploadInProgress:
    case autofill::PaymentsBubbleType::kUploadComplete:
      return;
    default:
      break;
  }
  controller->OnSaveButton({});
  controller->OnBubbleClosed(autofill::PaymentsUiClosedReason::kAccepted);
}

}  // namespace

AutofillBubbleHandlerImpl::AutofillBubbleHandlerImpl(
    BrowserWindowInterface* browser)
    : scoped_user_data_(browser->GetUnownedUserDataHost(), *this) {}

AutofillBubbleHandlerImpl::~AutofillBubbleHandlerImpl() = default;

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowSaveCreditCardBubble(
    content::WebContents* web_contents,
    autofill::SaveCardBubbleController* controller,
    bool is_user_gesture) {
  if (PageImpl* page = PageShowing(web_contents)) {
    auto contents = std::make_shared<base::WeakPtr<content::WebContents>>(
        web_contents->GetWeakPtr());
    page->RequestCreditCardInfoSave([contents](bool save) {
      AnswerCardSave(std::exchange(*contents, nullptr).get(), save);
    });
  }
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowSaveAddressProfileBubble(
    content::WebContents* web_contents,
    std::unique_ptr<autofill::SaveAddressBubbleController> controller,
    bool is_user_gesture) {
  if (PageImpl* page = PageShowing(web_contents)) {
    auto holder = std::make_shared<
        std::unique_ptr<autofill::SaveAddressBubbleController>>(
        std::move(controller));
    // The bubble's Save or its No thanks, then the bubble closing, as ArcCore's
    // request answers.
    page->RequestAddressEntrySave([holder](bool save) {
      std::unique_ptr<autofill::SaveAddressBubbleController> bubble =
          std::move(*holder);
      if (!bubble) {
        return;
      }
      bubble->OnUserDecision(
          save ? autofill::AutofillClient::AddressPromptUserDecision::kAccepted
               : autofill::AutofillClient::AddressPromptUserDecision::kDeclined,
          bubble->GetAutofillProfile());
      bubble->OnBubbleClosed();
    });
  }
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowUpdateAddressProfileBubble(
    content::WebContents* web_contents,
    std::unique_ptr<autofill::UpdateAddressBubbleController> controller,
    bool is_user_gesture) {
  return NoBubble();
}

autofill::AutofillBubbleBase* AutofillBubbleHandlerImpl::ShowIbanBubble(
    content::WebContents* web_contents,
    autofill::IbanBubbleController* controller,
    bool is_user_gesture,
    autofill::IbanBubbleType bubble_type) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowOfferNotificationBubble(
    content::WebContents* web_contents,
    autofill::OfferNotificationBubbleController* controller,
    bool is_user_gesture) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowSaveAutofillAiDataBubble(
    content::WebContents* web_contents,
    autofill::AutofillAiImportDataController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowAutofillAiLocalSaveNotification(
    content::WebContents* web_contents,
    autofill::AutofillAiImportDataController* controller) {
  return NoBubble();
}

#if BUILDFLAG(ENABLE_DICE_SUPPORT)
autofill::AutofillBubbleBase* AutofillBubbleHandlerImpl::ShowAddressSignInPromo(
    content::WebContents* web_contents,
    const autofill::AutofillProfile& autofill_profile) {
  return NoBubble();
}
#endif

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowFilledCardInformationBubble(
    content::WebContents* web_contents,
    autofill::FilledCardInformationBubbleController* controller,
    bool is_user_gesture) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowVirtualCardEnrollBubble(
    content::WebContents* web_contents,
    autofill::VirtualCardEnrollBubbleController* controller,
    bool is_user_gesture) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowVirtualCardEnrollConfirmationBubble(
    content::WebContents* web_contents,
    autofill::VirtualCardEnrollBubbleController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowMandatoryReauthBubble(
    content::WebContents* web_contents,
    autofill::MandatoryReauthBubbleController* controller,
    bool is_user_gesture,
    autofill::MandatoryReauthBubbleType bubble_type) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowSaveCardConfirmationBubble(
    content::WebContents* web_contents,
    autofill::SaveCardBubbleController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowSaveIbanConfirmationBubble(
    content::WebContents* web_contents,
    autofill::IbanBubbleController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowOmniboxAutofillBubble(
    content::WebContents* web_contents,
    autofill::OmniboxAutofillBubbleController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowPaymentsChurnedUsersBubble(
    content::WebContents* web_contents,
    autofill::PaymentsChurnedUsersBubbleController* controller,
    bool is_user_gesture) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowPaymentsChurnedUsersConfirmationBubble(
    content::WebContents* web_contents,
    autofill::PaymentsChurnedUsersBubbleController* controller) {
  return NoBubble();
}

autofill::AutofillBubbleBase*
AutofillBubbleHandlerImpl::ShowWalletReminderNoticeBubble(
    content::WebContents* web_contents,
    autofill::WalletReminderNoticeBubbleController* controller,
    bool is_user_gesture) {
  return NoBubble();
}

}  // namespace ody
