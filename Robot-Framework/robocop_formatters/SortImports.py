"""Robocop formatter that alphabetizes settings imports by type."""

from robocop.formatter.disablers import skip_section_if_disabled
from robocop.formatter.formatters import Formatter


class SortImports(Formatter):
    """Sort Library, Resource, and Variables settings by their import name."""

    IMPORT_TYPES = {"LIBRARY", "RESOURCE", "VARIABLES"}

    @skip_section_if_disabled
    def visit_SettingSection(self, node):
        for import_type in self.IMPORT_TYPES:
            imports = [
                setting for setting in node.body if setting.type == import_type
            ]
            if len(imports) < 2:
                continue
            sorted_imports = iter(
                sorted(imports, key=lambda setting: setting.name.casefold())
            )
            node.body = [
                next(sorted_imports) if setting.type == import_type else setting
                for setting in node.body
            ]
        return node
