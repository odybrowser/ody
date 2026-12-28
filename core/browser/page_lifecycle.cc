// Copyright 2026 The Ody Authors
// Use of this source code is governed by the license in the LICENSE file.

#include "ody/browser/page_lifecycle.h"

#include <algorithm>
#include <optional>
#include <utility>
#include <vector>

#include "base/functional/bind.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "chrome/browser/performance_manager/policies/cannot_discard_reason.h"
#include "chrome/browser/performance_manager/policies/discard_eligibility_policy.h"
#include "chrome/browser/performance_manager/policies/page_discarding_helper.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit_observer.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit_state.mojom.h"
#include "chrome/browser/resource_coordinator/tab_lifecycle_unit_external.h"
#include "chrome/browser/resource_coordinator/tab_lifecycle_unit_source.h"
#include "chrome/browser/resource_coordinator/utils.h"
#include "components/performance_manager/public/decorators/page_live_state_decorator.h"
#include "components/performance_manager/public/freezing/cannot_freeze_reason.h"
#include "components/performance_manager/public/freezing/freezing.h"
#include "components/performance_manager/public/graph/graph.h"
#include "components/performance_manager/public/graph/page_node.h"
#include "components/performance_manager/public/performance_manager.h"
#include "content/public/browser/browser_task_traits.h"
#include "content/public/browser/browser_thread.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "ody/browser/page_connections.h"
#include "ody/browser/page_impl.h"
#include "third_party/blink/public/mojom/frame/sudden_termination_disabler_type.mojom.h"

namespace ody {
namespace {

using performance_manager::PageNode;
using performance_manager::freezing::CannotFreezeReason;
using performance_manager::freezing::CannotFreezeReasonSet;
using performance_manager::policies::CanDiscardResult;
using performance_manager::policies::CannotDiscardReason;
using performance_manager::policies::DiscardEligibilityPolicy;
using performance_manager::policies::PageDiscardingHelper;

void Report(base::WeakPtr<content::WebContents> contents) {
  PageImpl* page =
      contents ? PageImpl::FromWebContents(contents.get()) : nullptr;
  if (page) {
    page->OnLifecycleChanged();
  }
}

void ReportEdit(base::WeakPtr<content::WebContents> contents) {
  PageImpl* page =
      contents ? PageImpl::FromWebContents(contents.get()) : nullptr;
  if (page) {
    page->OnInteracted();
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

  void OnHadUserEditsChanged(const PageNode* page_node) override {
    if (!page_node->HadUserEdits()) {
      return;
    }
    content::GetUIThreadTaskRunner({})->PostTask(
        FROM_HERE, base::BindOnce(&ReportEdit, page_node->GetWebContents()));
  }
};

void Add(std::vector<LifecycleBlock>& blocks, LifecycleBlock block) {
  if (std::ranges::find(blocks, block) == blocks.end()) {
    blocks.push_back(block);
  }
}

LifecycleBlock ToBlock(CannotDiscardReason reason) {
  switch (reason) {
    case CannotDiscardReason::kAlreadyDiscarded:
      return LifecycleBlock::kDiscarded;
    case CannotDiscardReason::kDiscardAttempted:
      return LifecycleBlock::kDiscardAttempted;
    case CannotDiscardReason::kVisible:
    case CannotDiscardReason::kActiveTab:
      return LifecycleBlock::kVisible;
    case CannotDiscardReason::kRecentlyVisible:
      return LifecycleBlock::kRecentlyVisible;
    case CannotDiscardReason::kAudible:
    case CannotDiscardReason::kRecentlyAudible:
    case CannotDiscardReason::kPictureInPicture:
      return LifecycleBlock::kPlayback;
    case CannotDiscardReason::kCapturingVideo:
    case CannotDiscardReason::kCapturingAudio:
    case CannotDiscardReason::kBeingMirrored:
    case CannotDiscardReason::kCapturingWindow:
    case CannotDiscardReason::kCapturingDisplay:
      return LifecycleBlock::kCapture;
    case CannotDiscardReason::kConnectedToBluetooth:
    case CannotDiscardReason::kConnectedToUSB:
      return LifecycleBlock::kConnection;
    case CannotDiscardReason::kFormInteractions:
    case CannotDiscardReason::kUserEdits:
      return LifecycleBlock::kUnsavedInput;
    case CannotDiscardReason::kBackgroundActivity:
      return LifecycleBlock::kPendingWork;
    case CannotDiscardReason::kNotificationsEnabled:
      return LifecycleBlock::kNotifications;
    case CannotDiscardReason::kDevToolsOpen:
      return LifecycleBlock::kDevTools;
    case CannotDiscardReason::kOptedOut:
    case CannotDiscardReason::kExtensionProtected:
    case CannotDiscardReason::kPinnedTab:
      return LifecycleBlock::kOptedOut;
    case CannotDiscardReason::kNotATab:
    case CannotDiscardReason::kNoMainFrame:
    case CannotDiscardReason::kPdf:
    case CannotDiscardReason::kNotWebOrInternal:
    case CannotDiscardReason::kInvalidURL:
    case CannotDiscardReason::kGlicShared:
    case CannotDiscardReason::kWebApp:
      return LifecycleBlock::kUnsupported;
  }
}

std::optional<LifecycleBlock> ToBlock(CannotFreezeReason reason) {
  switch (reason) {
    case CannotFreezeReason::kVisible:
      return LifecycleBlock::kVisible;
    case CannotFreezeReason::kRecentlyVisible:
      return LifecycleBlock::kRecentlyVisible;
    case CannotFreezeReason::kAudible:
    case CannotFreezeReason::kRecentlyAudible:
      return LifecycleBlock::kPlayback;
    case CannotFreezeReason::kCapturingVideo:
    case CannotFreezeReason::kCapturingAudio:
    case CannotFreezeReason::kBeingMirrored:
    case CannotFreezeReason::kCapturingWindow:
    case CannotFreezeReason::kCapturingDisplay:
      return LifecycleBlock::kCapture;
    case CannotFreezeReason::kConnectedToUsbDevice:
    case CannotFreezeReason::kConnectedToBluetoothDevice:
    case CannotFreezeReason::kConnectedToHidDevice:
    case CannotFreezeReason::kConnectedToSerialPort:
    case CannotFreezeReason::kWebRTC:
      return LifecycleBlock::kConnection;
    case CannotFreezeReason::kHoldingWebLock:
    case CannotFreezeReason::kHoldingIndexedDBLock:
    case CannotFreezeReason::kHoldingBlockingIndexedDBLock:
    case CannotFreezeReason::kLoading:
      return LifecycleBlock::kPendingWork;
    case CannotFreezeReason::kNotificationPermission:
      return LifecycleBlock::kNotifications;
    case CannotFreezeReason::kFreezingOriginTrialOptOut:
    case CannotFreezeReason::kOptedOut:
      return LifecycleBlock::kOptedOut;
    case CannotFreezeReason::kWebUI:
      return LifecycleBlock::kUnsupported;
    case CannotFreezeReason::kMostRecentlyUsed:
      return std::nullopt;
  }
}

bool KeepsWorkAlive(CannotFreezeReason reason) {
  switch (reason) {
    case CannotFreezeReason::kConnectedToUsbDevice:
    case CannotFreezeReason::kConnectedToBluetoothDevice:
    case CannotFreezeReason::kConnectedToHidDevice:
    case CannotFreezeReason::kConnectedToSerialPort:
    case CannotFreezeReason::kWebRTC:
    case CannotFreezeReason::kHoldingWebLock:
    case CannotFreezeReason::kHoldingIndexedDBLock:
    case CannotFreezeReason::kHoldingBlockingIndexedDBLock:
    case CannotFreezeReason::kLoading:
    case CannotFreezeReason::kCapturingVideo:
    case CannotFreezeReason::kCapturingAudio:
    case CannotFreezeReason::kBeingMirrored:
    case CannotFreezeReason::kCapturingWindow:
    case CannotFreezeReason::kCapturingDisplay:
      return true;
    default:
      return false;
  }
}

bool HasBeforeUnloadHandler(content::WebContents* contents) {
  bool found = false;
  contents->GetPrimaryMainFrame()->ForEachRenderFrameHost(
      [&found](content::RenderFrameHost* host) {
        found = found || host->GetSuddenTerminationDisablerState(
                             blink::mojom::SuddenTerminationDisablerType::
                                 kBeforeUnloadHandler);
      });
  return found;
}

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

void AddOpenWork(std::vector<LifecycleBlock>& blocks,
                 content::WebContents* contents,
                 const PageNode* node) {
  if (UsesSocket(contents)) {
    Add(blocks, LifecycleBlock::kConnection);
  }
  if (UsesSharedWorker(node)) {
    Add(blocks, LifecycleBlock::kPendingWork);
  }
}

LifecycleAnswer Answer(std::vector<LifecycleBlock> blocks) {
  LifecycleAnswer answer;
  answer.outcome = blocks.empty() ? LifecycleAnswer::Outcome::kDone
                                  : LifecycleAnswer::Outcome::kRefused;
  answer.blocks = std::move(blocks);
  return answer;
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

LifecycleAnswer GetFreezeAnswer(content::WebContents* contents) {
  if (GetPageLifecycle(contents) == Lifecycle::kDiscarded) {
    return Answer({LifecycleBlock::kDiscarded});
  }
  base::WeakPtr<PageNode> node = NodeFor(contents);
  if (!node) {
    return {};
  }
  auto details =
      performance_manager::freezing::GetCanFreezeDetailsForPageNode(node.get());
  CannotFreezeReasonSet reasons = details.cannot_freeze_reasons;
  reasons.PutAll(details.cannot_freeze_reasons_connected_pages);
  std::vector<LifecycleBlock> blocks;
  for (CannotFreezeReason reason : reasons) {
    if (auto block = ToBlock(reason)) {
      Add(blocks, *block);
    }
  }
  if (content::DevToolsAgentHost::IsDebuggerAttached(contents)) {
    Add(blocks, LifecycleBlock::kDevTools);
  }
  AddOpenWork(blocks, contents, node.get());
  return Answer(std::move(blocks));
}

LifecycleAnswer DiscardPage(content::WebContents* contents, bool counted) {
  if (GetPageLifecycle(contents) == Lifecycle::kDiscarded) {
    return Answer({LifecycleBlock::kDiscarded});
  }
  base::WeakPtr<PageNode> node = NodeFor(contents);
  auto* policy = DiscardEligibilityPolicy::GetFromGraph();
  auto* helper = PageDiscardingHelper::GetFromGraph();
  if (!node || !policy || !helper) {
    return {};
  }
  const auto reason = ::mojom::LifecycleUnitDiscardReason::PROACTIVE;
  std::vector<CannotDiscardReason> reasons;
  CanDiscardResult result =
      policy->CanDiscard(node.get(), reason,
                         /*ignore_recent_visibility=*/true, &reasons);
  std::vector<LifecycleBlock> blocks;
  for (CannotDiscardReason cannot : reasons) {
    Add(blocks, ToBlock(cannot));
  }
  auto details =
      performance_manager::freezing::GetCanFreezeDetailsForPageNode(node.get());
  for (CannotFreezeReason cannot : details.cannot_freeze_reasons) {
    if (KeepsWorkAlive(cannot)) {
      Add(blocks, *ToBlock(cannot));
    }
  }
  if (HasBeforeUnloadHandler(contents)) {
    Add(blocks, LifecycleBlock::kUnsavedInput);
  }
  AddOpenWork(blocks, contents, node.get());
  if (!blocks.empty()) {
    return Answer(std::move(blocks));
  }
  if (result != CanDiscardResult::kEligible || !counted) {
    return {};
  }
  LifecycleAnswer answer;
  answer.outcome = helper->ImmediatelyDiscardMultiplePages(
                       {node.get()}, reason, /*ignore_recent_visibility=*/true)
                       ? LifecycleAnswer::Outcome::kDone
                       : LifecycleAnswer::Outcome::kFailed;
  return answer;
}

}  // namespace ody
