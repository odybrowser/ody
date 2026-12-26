package enum SearchChoices {
    package static func offered<Engine: Equatable>(
        from engines: [Engine], default chosen: Engine?, isPrepopulated: (Engine) -> Bool
    ) -> [Engine] {
        engines.filter { isPrepopulated($0) || $0 == chosen }
    }

    package static func choice<Engine>(for keyword: String?, among engines: [Engine], keyword of: (Engine) -> String)
        -> Engine?
    {
        engines.first { of($0) == keyword }
    }
}
