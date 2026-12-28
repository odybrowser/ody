#include "ody/browser/page_connections.h"

#include "components/performance_manager/public/graph/frame_node.h"
#include "components/performance_manager/public/graph/graph_operations.h"
#include "components/performance_manager/public/graph/page_node.h"
#include "components/performance_manager/public/graph/worker_node.h"
#include "content/public/browser/document_user_data.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_impl.h"

namespace ody {
namespace {

using performance_manager::FrameNode;
using performance_manager::WorkerNode;

class SocketUse : public content::DocumentUserData<SocketUse> {
 public:
  ~SocketUse() override = default;

 private:
  explicit SocketUse(content::RenderFrameHost* frame)
      : content::DocumentUserData<SocketUse>(frame) {}

  friend content::DocumentUserData<SocketUse>;
  DOCUMENT_USER_DATA_KEY_DECL();
};

DOCUMENT_USER_DATA_KEY_IMPL(SocketUse);

bool IsOrStartsSharedWorker(const WorkerNode* worker) {
  if (worker->GetWorkerType() == WorkerNode::WorkerType::kShared) {
    return true;
  }
  if (worker->GetWorkerType() != WorkerNode::WorkerType::kDedicated) {
    return false;
  }
  for (const WorkerNode* child : worker->GetChildWorkers()) {
    if (IsOrStartsSharedWorker(child)) {
      return true;
    }
  }
  return false;
}

}

void NoteSocket(content::RenderFrameHost* frame) {
  if (!frame) {
    return;
  }
  SocketUse::GetOrCreateForCurrentDocument(frame);
  if (PageImpl* page = PageImpl::FromWebContents(
          content::WebContents::FromRenderFrameHost(frame))) {
    page->OnSocketOpened();
  }
}

bool UsesSocket(content::WebContents* contents) {
  bool found = false;
  contents->GetPrimaryMainFrame()->ForEachRenderFrameHost(
      [&found](content::RenderFrameHost* frame) {
        found = found || SocketUse::GetForCurrentDocument(frame);
      });
  return found;
}

bool UsesSharedWorker(const performance_manager::PageNode* page) {
  for (const FrameNode* frame :
       performance_manager::GraphOperations::GetFrameNodes(page)) {
    for (const WorkerNode* worker : frame->GetChildWorkerNodes()) {
      if (IsOrStartsSharedWorker(worker)) {
        return true;
      }
    }
  }
  return false;
}

}
