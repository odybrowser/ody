// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "ody/browser/page_lifecycle.h"

#include "base/functional/bind.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit_observer.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit_state.mojom.h"
#include "chrome/browser/resource_coordinator/tab_lifecycle_unit_external.h"
#include "chrome/browser/resource_coordinator/tab_lifecycle_unit_source.h"
#include "chrome/browser/resource_coordinator/utils.h"
#include "components/performance_manager/public/decorators/page_live_state_decorator.h"
#include "components/performance_manager/public/graph/graph.h"
#include "components/performance_manager/public/graph/page_node.h"
#include "components/performance_manager/public/performance_manager.h"
#include "content/public/browser/browser_task_traits.h"
#include "content/public/browser/browser_thread.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_impl.h"

namespace ody {
namespace {

using performance_manager::PageNode;

void Report(base::WeakPtr<content::WebContents> contents) {
  PageImpl* page =
      contents ? PageImpl::FromWebContents(contents.get()) : nullptr;
  if (page) {
    page->OnLifecycleChanged();
  }
}

class LifecycleRelay : public resource_coordinator::LifecycleUnitObserver,
                       public performance_manager::PageNodeObserver {
 public:
  LifecycleRelay() {
    resource_coordinator::GetTabLifecycleUnitSource()->AddLifecycleObserver(
        this);
    if (performance_manager::PerformanceManager::IsAvailable()) {
      performance_manager::PerformanceManager::GetGraph()->AddPageNodeObserver(
          this);
    }
  }

  void OnLifecycleUnitStateChanged(
      resource_coordinator::LifecycleUnit* lifecycle_unit,
      ::mojom::LifecycleUnitState last_state) override {
    auto* tab = lifecycle_unit->AsTabLifecycleUnitExternal();
    content::WebContents* contents = tab ? tab->GetWebContents() : nullptr;
    if (contents) {
      Report(contents->GetWeakPtr());
    }
  }

  void OnPageLifecycleStateChanged(const PageNode* page_node) override {
    content::GetUIThreadTaskRunner({})->PostTask(
        FROM_HERE, base::BindOnce(&Report, page_node->GetWebContents()));
  }
};

base::WeakPtr<PageNode> NodeFor(content::WebContents* contents) {
  if (!contents || !performance_manager::PerformanceManager::IsAvailable()) {
    return nullptr;
  }
  base::WeakPtr<PageNode> node =
      performance_manager::PerformanceManager::GetPrimaryPageNodeForWebContents(
          contents);
  if (!node || !performance_manager::PageLiveStateDecorator::Data::FromPageNode(
                   node.get())) {
    return nullptr;
  }
  return node;
}

}  // namespace

void ObservePageLifecycles() {
  static base::NoDestructor<LifecycleRelay> relay;
}

Lifecycle GetPageLifecycle(content::WebContents* contents) {
  auto* tab =
      contents
          ? resource_coordinator::TabLifecycleUnitExternal::FromWebContents(
                contents)
          : nullptr;
  if (!tab) {
    return Lifecycle::kActive;
  }
  if (tab->GetTabState() == ::mojom::LifecycleUnitState::DISCARDED) {
    return Lifecycle::kDiscarded;
  }
  base::WeakPtr<PageNode> node = NodeFor(contents);
  return node && node->GetLifecycleState() == PageNode::LifecycleState::kFrozen
             ? Lifecycle::kFrozen
             : Lifecycle::kActive;
}

}  // namespace ody
