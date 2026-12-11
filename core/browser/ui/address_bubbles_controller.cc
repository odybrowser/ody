// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/ui/autofill/address_bubbles_controller.h"

#include <utility>

#include "base/feature_list.h"
#include "chrome/browser/ui/autofill/chrome_autofill_client.h"
#include "components/autofill/core/common/autofill_features.h"

namespace autofill {

// Chrome's own without the iOS promo after a save, as ArcCore's: the promo
// reads Chrome's window.
void AddressBubblesController::OnUserDecision(
    AutofillClient::AddressPromptUserDecision decision,
    base::optional_ref<const AutofillProfile> profile) {
  if (decision == AutofillClient::AddressPromptUserDecision::kEditDeclined) {
    shown_by_user_gesture_ = false;
    QueueOrShowBubble(/*force_show=*/true);
    return;
  }
  if (address_profile_save_prompt_callback_) {
    std::move(address_profile_save_prompt_callback_).Run(decision, profile);
    MaybeShowSignInPromo(profile);
  }
  if (decision == AutofillClient::AddressPromptUserDecision::kDeclined &&
      !user_has_any_profile_saved_ &&
      base::FeatureList::IsEnabled(
          features::kAutofillAddressUserDeclinedSaveSurvey)) {
    if (auto* autofill_client =
            ChromeAutofillClient::FromWebContents(web_contents())) {
      autofill_client->TriggerDeclinedSaveAddressReasonSurvey();
    }
  }
}

}  // namespace autofill
