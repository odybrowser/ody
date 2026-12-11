// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/ui/passwords/password_cross_domain_confirmation_popup_view.h"

#include "base/functional/callback.h"

// As ArcCore's: no popup, and neither callback is run.
// static
base::WeakPtr<PasswordCrossDomainConfirmationPopupView>
PasswordCrossDomainConfirmationPopupView::Show(
    base::WeakPtr<PasswordCrossDomainConfirmationPopupControllerInterface>
        controller,
    const GURL& domain,
    const std::u16string& password_hostname,
    base::OnceClosure confirmation_callback,
    base::OnceClosure cancel_callback) {
  return nullptr;
}
