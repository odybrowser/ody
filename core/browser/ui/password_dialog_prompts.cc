// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/ui/passwords/password_dialog_prompts.h"

#include <memory>

namespace {

// As ArcCore's three prompts: none of them shows anything.
class NullAccountChooserPrompt : public AccountChooserPrompt {
 public:
  void ShowAccountChooser() override {}
  void ControllerGone() override {}
};

class NullAutoSigninFirstRunPrompt : public AutoSigninFirstRunPrompt {
 public:
  void ShowAutoSigninPrompt() override {}
  void ControllerGone() override {}
};

class NullCredentialLeakPrompt : public CredentialLeakPrompt {
 public:
  void ShowCredentialLeakPrompt() override {}
  views::Widget* GetWidgetForTesting() override { return nullptr; }
};

}  // namespace

std::unique_ptr<AccountChooserPrompt> CreateAccountChooserPromptView(
    CredentialManagerDialogController* controller,
    content::WebContents* web_contents) {
  return std::make_unique<NullAccountChooserPrompt>();
}

std::unique_ptr<AutoSigninFirstRunPrompt> CreateAutoSigninPromptView(
    CredentialManagerDialogController* controller,
    content::WebContents* web_contents) {
  return std::make_unique<NullAutoSigninFirstRunPrompt>();
}

std::unique_ptr<CredentialLeakPrompt> CreateCredentialLeakPromptView(
    CredentialLeakDialogController* controller,
    content::WebContents* web_contents) {
  return std::make_unique<NullCredentialLeakPrompt>();
}
