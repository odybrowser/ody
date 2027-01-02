from __future__ import annotations

from dataclasses import dataclass

from architecture.packages import Target

FEATURE_TARGETS = "the feature targets"
ANY_PACKAGE = "any package"
FEATURES = "ui/Sources/Ody/Features"
RULES_FILE = "scripts/architecture/rules.py"

PORTABLE_SYSTEM_MODULES = ("Foundation", "Observation", "Dispatch", "Synchronization", "RegexBuilder", "Swift")
ENGINE_ADAPTERS = ("ODKLive", "ODKStub")
ENGINE_MODULES = ENGINE_ADAPTERS + ("ODYCore",)


@dataclass(frozen=True)
class Rule:
    role: str
    portable: bool = False
    targets: tuple[str, ...] = ()
    products: tuple[str, ...] = ()


@dataclass(frozen=True)
class PlatformImport:
    path: str
    module: str
    reason: str


FEATURE_RULE = Rule(
    "A feature target holds one feature's portable rules and depends on OdyIdentity at most.",
    portable=True,
    targets=("OdyIdentity",),
)

RULES = {
    "OdyIdentity": Rule("OdyIdentity holds the typed identifiers and depends on nothing.", portable=True),
    "OdyDomain": Rule(
        "OdyDomain holds the records and their edits, under every feature.",
        portable=True,
        targets=("OdyIdentity",),
        products=("OrderedCollections", "IdentifiedCollections"),
    ),
    "OdyApplication": Rule(
        "OdyApplication holds the shared feature code, over the domain and under persistence and the Mac app.",
        portable=True,
        targets=("OdyIdentity", "OdyDomain", FEATURE_TARGETS),
        products=("IdentifiedCollections",),
    ),
    "OdyPersistence": Rule(
        "OdyPersistence answers OdyApplication's storage interfaces with SQLite and knows no Mac view or engine.",
        portable=True,
        targets=("OdyIdentity", "OdyDomain", "OdyApplication", FEATURE_TARGETS),
        products=("GRDB", "IdentifiedCollections"),
    ),
    "Ody": Rule(
        "Ody is the Mac app as a library. It reaches the engine through ODK's protocols and links no adapter.",
        targets=("OdyIdentity", "OdyDomain", "OdyApplication", "OdyPersistence", FEATURE_TARGETS),
        products=(ANY_PACKAGE,),
    ),
    "OdyLive": Rule(
        "OdyLive gives the app the Chromium adapter and nothing else.",
        targets=("Ody",),
        products=("ODKLive",),
    ),
    "OdyStub": Rule(
        "OdyStub gives the app the stub adapter and nothing else.",
        targets=("Ody",),
        products=("ODKStub",),
    ),
    "ODK": Rule(
        "ODK declares the engine's protocols and depends on no adapter and not on Core.",
        products=(ANY_PACKAGE,),
    ),
    "ODKLive": Rule("ODKLive answers ODK with Core.", targets=("ODK", "ODYCore"), products=(ANY_PACKAGE,)),
    "ODKStub": Rule(
        "ODKStub answers ODK with placeholders and never reaches Core.",
        targets=("ODK",),
        products=(ANY_PACKAGE,),
    ),
    "ODYCore": Rule("ODYCore is core/objc/ODYCore.h as a module."),
}

PLATFORM_IMPORTS = (
    PlatformImport(
        "ui/Sources/Ody/Features/Capture/CaptureMarkGeometry.swift",
        "CoreGraphics",
        "CGRect's edges and CGPoint's equality are CoreGraphics members on a Mac, and Foundation's on other platforms.",
    ),
    PlatformImport(
        "ui/Sources/Ody/Features/LittleOdy/LittleSession.swift",
        "CoreGraphics",
        "CGPoint and CGSize are Codable through CoreGraphics on a Mac, and through Foundation on other platforms.",
    ),
    PlatformImport(
        "ui/Sources/OdyPersistence/Backups/BackupManifest.swift",
        "CryptoKit",
        "SHA-256 of a backup file. Foundation has none, and swift-crypto offers the same call on other platforms.",
    ),
)


def built_feature(target: Target) -> str:
    inside = target.directory.startswith(f"{FEATURES}/") and target.name not in RULES
    return target.directory[len(FEATURES) + 1 :] if inside else ""


def rule_for(target: Target) -> Rule | None:
    return FEATURE_RULE if built_feature(target) else RULES.get(target.name)


def allowed_targets(rule: Rule, features: set[str]) -> set[str]:
    named = {name for name in rule.targets if name != FEATURE_TARGETS}
    return named | features if FEATURE_TARGETS in rule.targets else named


def allows_module(rule: Rule, module: str) -> bool:
    return module in rule.products or (ANY_PACKAGE in rule.products and module not in ENGINE_MODULES)
