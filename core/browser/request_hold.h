#ifndef ODY_BROWSER_REQUEST_HOLD_H_
#define ODY_BROWSER_REQUEST_HOLD_H_

#include <optional>
#include <vector>

#include "base/timer/timer.h"
#include "content/public/browser/web_contents_observer.h"
#include "mojo/public/cpp/bindings/associated_remote.h"
#include "ody/common/page_operations.mojom.h"
#include "ody/public/page.h"

namespace ody {

class RequestHold : public content::WebContentsObserver {
 public:
  RequestHold(content::WebContents* page, Page::RequestCountCallback callback);
  RequestHold(const RequestHold&) = delete;
  RequestHold& operator=(const RequestHold&) = delete;
  ~RequestHold() override;

  bool IsStanding() const { return standing_; }

 private:
  void OnReply(uint32_t count);
  void End();
  void Answer(std::optional<int> count);

  void DidStartNavigation(content::NavigationHandle* handle) override;
  void RenderFrameCreated(content::RenderFrameHost* frame) override;
  void RenderFrameDeleted(content::RenderFrameHost* frame) override;
  void RenderFrameHostChanged(content::RenderFrameHost* old_host,
                              content::RenderFrameHost* new_host) override;
  void WebContentsDestroyed() override;

  Page::RequestCountCallback callback_;
  std::vector<mojo::AssociatedRemote<mojom::PageOperations>> remotes_;
  size_t waiting_ = 0;
  int total_ = 0;
  bool standing_ = false;
  base::OneShotTimer timer_;
};

}

#endif
