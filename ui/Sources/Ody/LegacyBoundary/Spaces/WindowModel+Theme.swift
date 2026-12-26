import OdyDomain

extension WindowModel {
    var theme: WindowTheme { space.map(features.spaces.theme(of:)) ?? .default }
}
