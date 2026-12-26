import Foundation
import OdyApplication

extension WindowModel {
    var addressLabel: String? { address.map(AddressLabel.text) }

    func addressLabel(in spaceID: UUID) -> String? {
        if spaceID == selectedSpaceID, features.spaces.creation == nil { return addressLabel }
        return selectedTabIDs[spaceID].flatMap { addressLabel(of: $0) }
    }

    func addressLabel(of tabID: UUID, whole: Bool = false) -> String? {
        guard let url = pages[tabID]?.url ?? state.tree.tab(tabID)?.url else { return nil }
        guard whole, let scheme = url.scheme else { return AddressLabel.text(url) }
        return String(url.absoluteString.dropFirst(scheme.count + 3))
    }

    var sidebarAddress: SidebarAddress {
        SidebarAddress(
            label: addressLabel(in: selectedSpaceID), awaitsPane: emptySplitViewPaneIndex != nil,
            inSplit: presentedTabIDs.count > 1, hasFavorites: sidebarContext == .global && !favorites.isEmpty,
            isPrivate: sidebarContext == .incognito)
    }
}
