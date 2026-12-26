#ifndef ODY_PUBLIC_ENGINE_H_
#define ODY_PUBLIC_ENGINE_H_

#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "ody/public/page.h"
#include "ody/public/profiles.h"

namespace ody {

using ReadyCallback = void (*)(void* context);

// Runs the browser process until the app quits. `ready` runs once, between
// Chromium's initialization and its run loop.
int RunEngine(int argc, const char** argv, ReadyCallback ready, void* context);

// Loads the profile if needed, then creates a page in `window_id`'s Browser
// for its context of `type`, in the background and without a load, or with the
// history of the closed tab Chrome recorded under `restorable_session_id` and
// `restored`. `completion` gets null if the engine isn't running or the profile
// can't load.
void CreatePage(
    const std::string& window_id,
    const std::string& profile_id,
    BrowserContextType type,
    std::optional<int32_t> restorable_session_id,
    Page::Observer* observer,
    std::function<void(std::unique_ptr<Page> page, bool restored)> completion);

// Binds the app's NSWindow to `window_id` once; a later call is ignored.
void AttachWindow(const std::string& window_id, void* ns_window);
// Closes `window_id`'s Browsers. Once they agreed to leave, each page runs its
// unload handler first; otherwise the pages are dropped.
void CloseWindow(const std::string& window_id);
// Runs the beforeunload handlers of the windows' pages, window by window, as
// Chrome's shutdown does, and stops at the first that keeps its page. Every
// page stays. On true, the windows hold their pages until they close.
void AskToLeaveWindows(const std::vector<std::string>& window_ids,
                       std::function<void(bool leave)> completion);
void CancelLeaveWindows(const std::vector<std::string>& window_ids);

// As ADK's engine feature for Arc's restore switch: whether a profile's first
// Browser restores its last session. Off until set.
void SetRestoresLastSession(bool restores);
// As ADK's onFinishedRestoringWindows: the app's windows of the last launch
// are back. A Browser restored for a window that isn't is closed.
void FinishedRestoringWindows();

// As Chrome's quit: each profile's session is saved and closed before its
// pages go, so they stay in the last session.
void SaveSessionsForQuit();

// As ArcCore's showTaskManager: Chrome's task manager in its own window, or
// that window brought forward.
void ShowTaskManager();

// As ArcCore's production shutdown: pages with unload handlers run them, the
// exit is marked clean and cookies and prefs are written, then `completion`
// runs, after 10 s at the latest. No Browser closes; the process exits with
// its windows.
void ShutDownForQuit(std::function<void()> completion);

}  // namespace ody

#endif  // ODY_PUBLIC_ENGINE_H_
