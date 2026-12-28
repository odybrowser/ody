from __future__ import annotations

from architecture.packages import Package, Product, Target
from architecture.rules import Rule, allowed_targets, allows_product, built_feature


class Graph:
    def __init__(self, packages: dict[str, Package]) -> None:
        self.packages = packages
        self.targets = [target for package in packages.values() for target in package.targets]
        self.by_name = {target.name: target for target in self.targets}
        self.products = {product for target in self.targets for product in target.products}
        self.internal = set(self.by_name)
        self.external = {module for product in self.products for module in self.modules(product)} - self.internal

    def manifest(self, target: Target) -> str:
        return self.packages[target.package].manifest

    def modules(self, product: Product) -> tuple[str, ...]:
        package = self.packages.get(product.package)
        return package.products.get(product.name, (product.name,)) if package else (product.name,)

    def declared(self, target: Target) -> set[str]:
        return set(target.targets) | {module for product in target.products for module in self.modules(product)}

    def allowed(self, target: Target, rule: Rule) -> set[str]:
        features = {other.name for other in self.packages[target.package].targets if built_feature(other)}
        products = {product for product in self.products if allows_product(rule, product.name)}
        return allowed_targets(rule, features) | {module for product in products for module in self.modules(product)}

    def reaches(self, start: str, goal: str) -> bool:
        seen: set[str] = set()
        pending = [start]
        while pending:
            name = pending.pop()
            if name == goal:
                return True
            if name not in seen and name in self.by_name:
                seen.add(name)
                pending += self.declared(self.by_name[name])
        return False
