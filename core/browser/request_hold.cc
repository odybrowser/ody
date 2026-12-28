#include "ody/browser/request_hold.h"

#include <utility>

#include "base/functional/bind.h"
#include "base/time/time.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "third_party/blink/public/common/associated_interfaces/associated_interface_provider.h"

namespace ody {
namespace {

constexpr base::TimeDelta kAnswerTime = base::Seconds(2);
constexpr base::TimeDelta kStandingTime = base::Seconds(1);

}

RequestHold::RequestHold(content::WebContents* page,
                         Page::RequestCountCallback callback)
    : content::WebContentsObserver(page), callback_(std::move(callback)) {
  std::vector<content::RenderFrameHost*> frames;
  page->GetPrimaryMainFrame()->ForEachRenderFrameHost(
      [&](content::RenderFrameHost* frame) {
        if (frame->IsActive() &&
            frame->GetMainFrame() == page->GetPrimaryMainFrame() &&
            frame->IsRenderFrameLive()) {
          frames.push_back(frame);
        }
      });
  waiting_ = frames.size();
  timer_.Start(FROM_HERE, kAnswerTime, this, &RequestHold::End);
  for (content::RenderFrameHost* frame : frames) {
    auto& remote = remotes_.emplace_back();
    frame->GetRemoteAssociatedInterfaces()->GetInterface(&remote);
    remote.set_disconnect_handler(
        base::BindOnce(&RequestHold::End, base::Unretained(this)));
    remote->CountRequests(
        base::BindOnce(&RequestHold::OnReply, base::Unretained(this)));
  }
}

RequestHold::~RequestHold() {
  Answer(std::nullopt);
}

void RequestHold::OnReply(uint32_t count) {
  total_ += count;
  if (--waiting_ > 0) {
    return;
  }
  if (total_ > 0) {
    const int total = total_;
    auto callback = std::exchange(callback_, nullptr);
    End();
    if (callback) {
      callback(total);
    }
    return;
  }
  standing_ = true;
  timer_.Start(FROM_HERE, kStandingTime, this, &RequestHold::End);
  Answer(0);
}

void RequestHold::End() {
  standing_ = false;
  timer_.Stop();
  remotes_.clear();
  Observe(nullptr);
  Answer(std::nullopt);
}

void RequestHold::Answer(std::optional<int> count) {
  if (auto callback = std::exchange(callback_, nullptr)) {
    callback(count);
  }
}

void RequestHold::DidStartNavigation(content::NavigationHandle* handle) {
  End();
}

void RequestHold::RenderFrameCreated(content::RenderFrameHost* frame) {
  End();
}

void RequestHold::RenderFrameDeleted(content::RenderFrameHost* frame) {
  End();
}

void RequestHold::RenderFrameHostChanged(content::RenderFrameHost* old_host,
                                         content::RenderFrameHost* new_host) {
  End();
}

void RequestHold::WebContentsDestroyed() {
  End();
}

}
