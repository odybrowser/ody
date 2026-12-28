#ifndef ODY_BROWSER_PAGE_CONNECTIONS_H_
#define ODY_BROWSER_PAGE_CONNECTIONS_H_

namespace content {
class RenderFrameHost;
class WebContents;
}

namespace performance_manager {
class PageNode;
}

namespace ody {

void NoteSocket(content::RenderFrameHost* frame);
bool UsesSocket(content::WebContents* contents);
bool UsesSharedWorker(const performance_manager::PageNode* page);

}

#endif
