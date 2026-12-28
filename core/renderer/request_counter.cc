#include "ody/renderer/request_counter.h"

#include <map>
#include <utility>
#include <vector>

#include "base/functional/bind.h"
#include "base/functional/callback.h"
#include "base/functional/function_ref.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/synchronization/lock.h"
#include "base/task/bind_post_task.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "third_party/blink/public/common/loader/url_loader_throttle.h"

namespace ody {
namespace {

constexpr base::TimeDelta kHold = base::Seconds(3);

class Requests {
 public:
  void Add(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    ++frames_[frame].count;
  }

  void Remove(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    auto found = frames_.find(frame);
    if (found == frames_.end()) {
      return;
    }
    if (found->second.count > 0) {
      --found->second.count;
    }
    Trim(found);
  }

  uint32_t Hold(const blink::LocalFrameToken& frame) {
    base::AutoLock hold(lock_);
    Frame& state = frames_[frame];
    if (state.count == 0) {
      state.held_until = base::TimeTicks::Now() + kHold;
    }
    return state.count;
  }

  void Release(const blink::LocalFrameToken& frame) {
    std::vector<base::OnceClosure> waiting;
    {
      base::AutoLock hold(lock_);
      auto found = frames_.find(frame);
      if (found == frames_.end()) {
        return;
      }
      found->second.held_until = base::TimeTicks();
      waiting = std::move(found->second.waiting);
      found->second.waiting.clear();
      Trim(found);
    }
    for (base::OnceClosure& resume : waiting) {
      std::move(resume).Run();
    }
  }

  base::TimeDelta Wait(const blink::LocalFrameToken& frame,
                       base::FunctionRef<base::OnceClosure()> resume) {
    base::AutoLock hold(lock_);
    auto found = frames_.find(frame);
    if (found == frames_.end() || found->second.held_until.is_null()) {
      return base::TimeDelta();
    }
    const base::TimeDelta left =
        found->second.held_until - base::TimeTicks::Now();
    if (!left.is_positive()) {
      found->second.held_until = base::TimeTicks();
      found->second.waiting.clear();
      return base::TimeDelta();
    }
    found->second.waiting.push_back(resume());
    return left;
  }

 private:
  struct Frame {
    uint32_t count = 0;
    base::TimeTicks held_until;
    std::vector<base::OnceClosure> waiting;
  };
  using Frames = std::map<blink::LocalFrameToken, Frame>;

  void Trim(Frames::iterator found) EXCLUSIVE_LOCKS_REQUIRED(lock_) {
    if (found->second.count == 0 && found->second.held_until.is_null() &&
        found->second.waiting.empty()) {
      frames_.erase(found);
    }
  }

  base::Lock lock_;
  Frames frames_ GUARDED_BY(lock_);
};

Requests& GetRequests() {
  static base::NoDestructor<Requests> requests;
  return *requests;
}

class CountingThrottle : public blink::URLLoaderThrottle {
 public:
  explicit CountingThrottle(const blink::LocalFrameToken& frame)
      : frame_(frame) {
    GetRequests().Add(frame_);
  }
  ~CountingThrottle() override { GetRequests().Remove(frame_); }

  void DetachFromCurrentSequence() override {}

  void WillStartRequest(network::ResourceRequest* request,
                        bool* defer) override {
    const base::TimeDelta wait = GetRequests().Wait(frame_, [this] {
      return base::BindPostTaskToCurrentDefault(base::BindOnce(
          &CountingThrottle::Resume, weak_factory_.GetWeakPtr()));
    });
    if (!wait.is_positive()) {
      return;
    }
    held_ = true;
    *defer = true;
    base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(
        FROM_HERE,
        base::BindOnce(&CountingThrottle::Resume, weak_factory_.GetWeakPtr()),
        wait);
  }

 private:
  void Resume() {
    if (std::exchange(held_, false)) {
      delegate_->Resume();
    }
  }

  const blink::LocalFrameToken frame_;
  bool held_ = false;
  base::WeakPtrFactory<CountingThrottle> weak_factory_{this};
};

}

std::unique_ptr<blink::URLLoaderThrottle> CountRequest(
    base::optional_ref<const blink::LocalFrameToken> frame) {
  return frame.has_value() ? std::make_unique<CountingThrottle>(*frame)
                           : nullptr;
}

uint32_t HoldRequests(const blink::LocalFrameToken& frame) {
  return GetRequests().Hold(frame);
}

void ReleaseRequests(const blink::LocalFrameToken& frame) {
  GetRequests().Release(frame);
}

}
