from __future__ import annotations

from architecture.packages import Target
from architecture.rules import ENGINE_ADAPTERS, PORTABLE_SYSTEM_MODULES, RULES_FILE, Rule, built_feature
from architecture.tree import MAC, feature_folder

TARGET_MAP = "docs/architecture/README.md#target-dependencies"
CORE = (
    "Only ODKLive imports ODYCore. Add the call to a protocol in odk/Sources/ODK "
    "and answer it in ODKLive and ODKStub."
)
ADAPTERS = (
    "Only the executable roots name an adapter: ODKLive in ui/Sources/OdyLive/main.swift "
    "and ODKStub in ui/Sources/OdyStub/main.swift."
)
ENGINE = (
    "ODK exposes AppKit types. Ask for what the code needs through a protocol on the portable side and answer it "
    f"with ODK in a {MAC}/ folder, as AdBlocker/BlockListEngine.swift and AdBlocker/{MAC}/EngineBlockLists.swift do."
)
FEATURE = (
    "Keep to the identifiers, or take the feature out of featureModules in ui/Package.swift "
    "so that it builds into OdyApplication."
)


def forbidden(target: Target, rule: Rule, module: str, reversed_edge: bool) -> str:
    if module == "ODYCore":
        advice = CORE
    elif module in ENGINE_ADAPTERS:
        advice = ADAPTERS
    elif module == "ODK" and rule.portable:
        advice = ENGINE
    elif reversed_edge:
        advice = (
            f"{module} depends on {target.name}, so this edge points the wrong way. "
            f"Declare the interface in {target.name} and implement it in {module}."
        )
    elif built_feature(target):
        advice = FEATURE
    elif rule.portable:
        advice = (
            f"If {module} builds without the Mac and {target.name} should use it, "
            f"name it for {target.name} in {RULES_FILE} and in {TARGET_MAP}."
        )
    else:
        advice = f"The target map is in {TARGET_MAP}."
    return f"{rule.role} {advice}"


def platform(path: str, module: str, conditional: bool) -> str:
    feature = feature_folder(path)
    where = (
        f"Keep the decision here on plain values and move the {module} half to Features/{feature}/{MAC}/, "
        "which builds into Ody."
        if feature
        else f"Take the {module} call behind a protocol that a file of Ody answers."
    )
    guarded = " An #if around the import does not make the file portable." if conditional else ""
    return (
        f"Portable code imports {', '.join(PORTABLE_SYSTEM_MODULES[:2])} and its target's declared dependencies. "
        f"{where}{guarded} A module that ships with Swift on every platform goes in PORTABLE_SYSTEM_MODULES "
        f"in {RULES_FILE}."
    )
