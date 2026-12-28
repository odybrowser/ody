#include "ody/renderer/request_counter.h"

#include <map>

#include "base/no_destructor.h"
#include "base/synchronization/lock.h"
#include "third_party/blink/public/common/loader/url_loader_throttle.h"

namespace ody {
namespace {

class Counts {
 public:
  void Add(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    ++counts_[frame];
  }
  void Remove(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    auto found = counts_.find(frame);
    if (found != counts_.end() && --found->second == 0) {
      counts_.erase(found);
    }
  }
  uint32_t Get(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    auto found = counts_.find(frame);
    return found == counts_.end() ? 0 : found->second;
  }

 private:
  base::Lock lock_;
  std::map<blink::LocalFrameToken, uint32_t> counts_ GUARDED_BY(lock_);
};

Counts& GetCounts() {
  static base::NoDestructor<Counts> counts;
  return *counts;
}

class CountingThrottle : public blink::URLLoaderThrottle {
 public:
  explicit CountingThrottle(const blink::LocalFrameToken& frame)
      : frame_(frame) {
    GetCounts().Add(frame_);
  }
  ~CountingThrottle() override { GetCounts().Remove(frame_); }
  void DetachFromCurrentSequence() override {}

 private:
  const blink::LocalFrameToken frame_;
};

}  // namespace

std::unique_ptr<blink::URLLoaderThrottle> CountRequest(
    base::optional_ref<const blink::LocalFrameToken> frame) {
  return frame.has_value() ? std::make_unique<CountingThrottle>(*frame)
                           : nullptr;
}

uint32_t RequestsInFlight(const blink::LocalFrameToken& frame) {
  return GetCounts().Get(frame);
}

}  // namespace ody
