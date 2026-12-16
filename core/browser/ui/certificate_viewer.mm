// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "chrome/browser/certificate_viewer.h"

#import <Cocoa/Cocoa.h>
#import <SecurityInterface/SFCertificatePanel.h>

#include "base/apple/bridging.h"
#include "base/apple/scoped_cftyperef.h"
#include "base/logging.h"
#include "chrome/browser/ui/webui/certificate_viewer/certificate_viewer_webui.h"
#include "net/cert/x509_certificate.h"
#include "net/cert/x509_util_apple.h"

namespace {

// As ArcCore's: the system's panel as a sheet on `window`, unless it couldn't
// read one of the chain's certificates.
bool ShowCertificatePanel(NSWindow* window, net::X509Certificate* cert) {
  base::apple::ScopedCFTypeRef<CFMutableArrayRef> chain =
      net::x509_util::CreateSecCertificateArrayForX509Certificate(
          cert, net::x509_util::InvalidIntermediateBehavior::kFail);
  NSArray* certificates = base::apple::CFToNSPtrCast(chain.get());
  bool readable = certificates != nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  for (id certificate in certificates) {
    const CSSM_X509_NAME* subject = nullptr;
    if (SecCertificateGetSubject((__bridge SecCertificateRef)certificate,
                                 &subject) != errSecSuccess ||
        !subject) {
      readable = false;
    }
  }
#pragma clang diagnostic pop
  if (!readable) {
    LOG(WARNING) << "macOS certificate panel cannot display this certificate";
    return false;
  }

  base::apple::ScopedCFTypeRef<SecPolicyRef> policy(SecPolicyCreateBasicX509());
  SFCertificatePanel* panel = [[SFCertificatePanel alloc] init];
  [panel setPolicies:@[ (__bridge id)policy.get() ]];
  [panel beginSheetForWindow:window
               modalDelegate:nil
              didEndSelector:nullptr
                 contextInfo:nullptr
                certificates:certificates
                   showGroup:YES];
  return true;
}

}  // namespace

// As ArcCore's certificate_viewer_mac.mm: the system's panel first, Chrome's
// WebUI viewer for a chain the panel can't show.
void ShowCertificateViewer(content::WebContents* web_contents,
                           gfx::NativeWindow parent,
                           net::X509Certificate* cert,
                           CertificateViewerEntrypoint entrypoint) {
  if (!ShowCertificatePanel(parent.GetNativeNSWindow(), cert)) {
    CertificateViewerDialog::ShowConstrained(cert->CopyCertBuffers(),
                                             web_contents, parent, entrypoint);
  }
}

void ShowCertificateViewerForClientAuth(content::WebContents* web_contents,
                                        gfx::NativeWindow parent,
                                        net::X509Certificate* cert) {
  ShowCertificatePanel(parent.GetNativeNSWindow(), cert);
}
