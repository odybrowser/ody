#ifndef ODY_BROWSER_PAGE_CONFIRMATIONS_H_
#define ODY_BROWSER_PAGE_CONFIRMATIONS_H_

#include <cstdint>
#include <map>

#include "base/memory/raw_ptr.h"
#include "base/memory/weak_ptr.h"
#include "base/scoped_observation.h"
#include "components/infobars/core/infobar_manager.h"
#include "ody/public/page.h"

namespace content {
class WebContents;
}

namespace ody {

class PageImpl;

class PageConfirmations : public infobars::InfoBarManager::Observer {
 public:
  PageConfirmations(PageImpl* page, content::WebContents* contents);
  PageConfirmations(const PageConfirmations&) = delete;
  PageConfirmations& operator=(const PageConfirmations&) = delete;
  ~PageConfirmations() override;

  bool Observes(content::WebContents* contents) const;

  void OnInfoBarAdded(infobars::InfoBar* infobar) override;
  void OnInfoBarRemoved(infobars::InfoBar* infobar, bool animate) override;
  void OnInfoBarReplaced(infobars::InfoBar* old_infobar,
                         infobars::InfoBar* new_infobar) override;
  void OnManagerWillBeDestroyed(infobars::InfoBarManager* manager) override;

 private:
  void Answer(uint64_t id, ConfirmationAnswer answer);
  void CloseAll();

  raw_ptr<PageImpl> page_;
  std::map<uint64_t, raw_ptr<infobars::InfoBar>> shown_;
  base::ScopedObservation<infobars::InfoBarManager,
                          infobars::InfoBarManager::Observer>
      observation_{this};
  base::WeakPtrFactory<PageConfirmations> weak_factory_{this};
};

}  // namespace ody

#endif  // ODY_BROWSER_PAGE_CONFIRMATIONS_H_
