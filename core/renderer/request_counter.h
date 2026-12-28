#ifndef ODY_RENDERER_REQUEST_COUNTER_H_
#define ODY_RENDERER_REQUEST_COUNTER_H_

#include <cstdint>
#include <memory>

#include "base/types/optional_ref.h"
#include "third_party/blink/public/common/tokens/tokens.h"

namespace blink {
class URLLoaderThrottle;
}

namespace ody {

std::unique_ptr<blink::URLLoaderThrottle> CountRequest(
    base::optional_ref<const blink::LocalFrameToken> frame);

uint32_t HoldRequests(const blink::LocalFrameToken& frame);

void ReleaseRequests(const blink::LocalFrameToken& frame);

}

#endif
